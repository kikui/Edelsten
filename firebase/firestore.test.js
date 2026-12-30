// Les règles de Firestore, essayées sur l'émulateur : `npm test`.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection, collectionGroup, deleteDoc, deleteField, doc, documentId, getDoc, getDocs, increment, limit,
  orderBy, query, serverTimestamp, setDoc, setLogLevel, startAfter, Timestamp, updateDoc, where, writeBatch,
} from 'firebase/firestore';

// Sinon chaque refus attendu remplit l'écran.
setLogLevel('silent');

let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-edelsten',
    firestore: { rules: readFileSync('firestore.rules', 'utf8') },
  });
});
beforeEach(() => env.clearFirestore());
after(() => env.cleanup());

const db = (uid) =>
  (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();
const id = (name) => name.padEnd(20, '0');
const feelingRef = (base, name, stone = 'quartz') =>
  doc(base, 'stones', stone, 'feelings', id(name));
const voiceRef = (base, uid, stone = 'quartz') => doc(base, 'stones', stone, 'voices', uid);
const trendsRef = (base) => doc(base, 'trends', 'all');

const feeling = (words, extra = {}) => ({
  author: 'Essai', words, text: '', date: serverTimestamp(), votes: 0, reports: 0, hidden: false, ...extra,
});
const counts = (people, words, stone = 'quartz') => ({
  stone,
  stones: {
    [stone]: {
      people: increment(people),
      words: Object.fromEntries(Object.entries(words).map(([word, by]) => [word, increment(by)])),
    },
  },
});
const choices = (byName) =>
  Object.fromEntries(Object.entries(byName).map(([name, words]) => [id(name), words]));

/** Une écriture de l'appli, dont un test change une partie ; `null` l'enlève. */
function write(uid, { feelings = {}, voice, trends, stone = 'quartz' }) {
  const base = db(uid);
  const batch = writeBatch(base);
  for (const [name, data] of Object.entries(feelings)) {
    const ref = feelingRef(base, name, stone);
    if (data === 'delete') batch.delete(ref);
    else if (typeof data === 'number') batch.update(ref, { votes: increment(data) });
    else if ('update' in data) batch.update(ref, data.update);
    else batch.set(ref, data);
  }
  if (voice) batch.set(voiceRef(base, uid, stone), { uid, ...voice });
  if (trends) batch.set(trendsRef(base), trends, { merge: true });
  return batch.commit();
}

const publish = (uid, name, words = ['calme', 'joie'], change = {}) =>
  write(uid, {
    feelings: { [name]: feeling(words) },
    voice: { choices: choices({ [name]: words.join(',') }), mine: id(name) },
    trends: counts(1, Object.fromEntries(words.map((word) => [word, 1]))),
    ...change,
  });
const vote = (uid, name, words = ['calme', 'joie'], change = {}) =>
  write(uid, {
    feelings: { [name]: 1 },
    voice: { choices: choices({ [name]: words.join(',') }), voted: id(name) },
    trends: counts(1, Object.fromEntries(words.map((word) => [word, 1]))),
    ...change,
  });

const trends = async (stone = 'quartz') =>
  (await getDoc(trendsRef(db()))).data().stones[stone];

describe('lire', () => {
  test('les ressentis et les tendances sont publics', async () => {
    await publish('ana', 'a');
    await assertSucceeds(getDoc(feelingRef(db(), 'a')));
    await assertSucceeds(getDoc(trendsRef(db())));
  });

  test('une liste est toujours limitée', async () => {
    const all = collection(db(), 'stones', 'quartz', 'feelings');
    const shown = query(all, where('hidden', '==', false));
    await assertSucceeds(getDocs(query(shown, orderBy('votes', 'desc'), limit(20))));
    await assertSucceeds(getDocs(query(shown, orderBy('date', 'desc'), limit(10))));
    // La suite, pour tous ou pour une tendance touchée.
    const after = [orderBy('votes', 'desc'), orderBy(documentId(), 'desc'), startAfter(3, id('z')), limit(10)];
    await assertSucceeds(getDocs(query(shown, ...after)));
    await assertSucceeds(getDocs(query(shown, where('words', 'array-contains', 'calme'), ...after)));
    await assertSucceeds(getDocs(query(shown, where('chakras', 'array-contains', 'coeur'), ...after)));
    await assertFails(getDocs(query(all, where('words', 'array-contains', 'calme'), ...after)));
    await assertFails(getDocs(query(shown, limit(31))));
    await assertFails(getDocs(query(all, orderBy('votes', 'desc'), limit(20))));
    await assertFails(getDocs(all));
  });

  test('les derniers, sur toutes les pierres, six au plus', async () => {
    await publish('ana', 'a');
    await publish('ana', 'r', ['courage'], { stone: 'ruby', trends: counts(1, { courage: 1 }, 'ruby') });
    await publish('bob', 'b');
    await env.withSecurityRulesDisabled((context) =>
      updateDoc(feelingRef(context.firestore(), 'b'), { reports: 3, hidden: true }));
    // La requête de l'accueil, sans compte.
    const latest = (count, ...filters) =>
      query(collectionGroup(db(), 'feelings'), ...filters, orderBy('date', 'desc'), limit(count));
    const visible = where('hidden', '==', false);
    const found = await assertSucceeds(getDocs(latest(6, visible)));
    assert.deepEqual(found.docs.map((one) => one.ref.path), [
      `stones/ruby/feelings/${id('r')}`, `stones/quartz/feelings/${id('a')}`,
    ]);
    await assertFails(getDocs(latest(7, visible)));
    await assertFails(getDocs(latest(6)));
  });

  test('une voix ne se lit que par la sienne', async () => {
    await publish('ana', 'a');
    await assertSucceeds(getDoc(voiceRef(db('ana'), 'ana')));
    await assertFails(getDoc(voiceRef(db('bob'), 'ana')));
    await assertFails(getDoc(voiceRef(db(), 'ana')));
    await assertFails(getDocs(query(collection(db('ana'), 'stones', 'quartz', 'voices'), limit(1))));
  });

  test('mes voix sur toutes les pierres, jamais celles des autres', async () => {
    await publish('ana', 'a');
    await publish('ana', 'r', ['courage'], {
      stone: 'ruby', trends: counts(1, { courage: 1 }, 'ruby'),
    });
    await vote('bob', 'a');
    const voices = (base, uid) => query(collectionGroup(base, 'voices'), where('uid', '==', uid));
    const mine = await assertSucceeds(getDocs(voices(db('ana'), 'ana')));
    assert.deepEqual(mine.docs.map((voice) => voice.ref.path).sort(), [
      'stones/quartz/voices/ana', 'stones/ruby/voices/ana',
    ]);
    await assertFails(getDocs(voices(db('bob'), 'ana')));
    await assertFails(getDocs(voices(db(), 'ana')));
    await assertFails(getDocs(query(collectionGroup(db('ana'), 'voices'), limit(1))));
  });

  test('un ressenti que j’ai voté, même supprimé par son auteur', async () => {
    await publish('ana', 'a');
    await vote('bob', 'a');
    await write('ana', {
      feelings: { a: 'delete' }, voice: { choices: {} }, trends: counts(-1, { calme: -1, joie: -1 }),
    });
    const gone = await assertSucceeds(getDoc(feelingRef(db('bob'), 'a')));
    assert.equal(gone.exists(), false);
  });
});

describe('publier', () => {
  test('mon ressenti compte pour une personne', async () => {
    await assertSucceeds(publish('ana', 'a'));
    await assertSucceeds(publish('bob', 'b', ['calme']));
    assert.deepEqual(await trends(), { people: 2, words: { calme: 2, joie: 1 } });
  });

  test('avec les quatorze mots', async () => {
    const all = [
      'calme', 'energie', 'courage', 'sommeil', 'joie', 'confiance', 'concentration',
      'creativite', 'douceur', 'reconfort', 'protection', 'ancrage', 'clarte', 'intuition',
    ];
    await assertSucceeds(publish('ana', 'a', all));
    await assertSucceeds(vote('bob', 'a', all));
    assert.equal((await trends()).words.intuition, 2);
  });

  const allNames = [
    'calme', 'energie', 'courage', 'sommeil', 'joie', 'confiance', 'concentration',
    'creativite', 'douceur', 'reconfort', 'protection', 'ancrage', 'clarte', 'intuition',
    'racine', 'sacre', 'plexus', 'coeur', 'gorge', 'oeil', 'couronne',
  ];
  const publishAll = (uid, name, text = '') => publish(uid, name, allNames, {
    feelings: {
      [name]: feeling(allNames.slice(0, 14), { chakras: allNames.slice(14), text }),
    },
  });

  // Le plus long à vérifier : les règles ont un nombre limité d'opérations par envoi.
  test('avec tous les mots, tous les chakras et un long texte', async () => {
    await assertSucceeds(publishAll('ana', 'a', 'Je dors bien. '.repeat(70)));
    await assertSucceeds(vote('bob', 'a', allNames));
    await assertSucceeds(write('ana', {
      feelings: { a: 'delete', b: feeling(['calme'], { chakras: ['coeur'] }) },
      voice: { choices: choices({ b: 'calme,coeur' }), mine: id('b') },
      trends: counts(0, Object.fromEntries(
        allNames.filter((name) => !['calme', 'coeur'].includes(name)).map((name) => [name, -1]),
      )),
    }));
    const { people, words } = await trends();
    assert.deepEqual([people, words.calme, words.coeur, words.joie, words.gorge], [2, 2, 2, 1, 1]);
    // Bob retire son vote : tout ce qu'il comptait part d'un coup.
    await assertSucceeds(write('bob', {
      voice: { choices: {}, voted: id('a') },
      trends: counts(-1, Object.fromEntries(allNames.map((name) => [name, -1]))),
    }));
    assert.equal((await trends()).words.couronne, 0);
  });

  test('sans chakra, comme avant ; avec, ils comptent comme les mots', async () => {
    const send = (chakras, by = { calme: 1, coeur: 1 }, said = 'calme,coeur') => write('ana', {
      feelings: { a: feeling(['calme'], { chakras }) },
      voice: { choices: choices({ a: said }), mine: id('a') },
      trends: counts(1, by),
    });
    await assertFails(send(['coeur'], { calme: 1 }));
    await assertFails(send(['coeur'], { calme: 1, coeur: 5 }));
    await assertFails(send(['coeur'], { calme: 1 }, 'calme'));
    await assertFails(send(['coeur', 'coeur'], undefined, 'calme,coeur,coeur'));
    await assertFails(send(['foie'], { calme: 1, foie: 1 }, 'calme,foie'));
    await assertFails(send(['joie'], { calme: 1, joie: 1 }, 'calme,joie'));
    await assertFails(send('coeur'));
    await assertSucceeds(send(['coeur']));
    assert.deepEqual(await trends(), { people: 1, words: { calme: 1, coeur: 1 } });
    // Voter sans les chakras du ressenti est refusé.
    await assertFails(vote('bob', 'a', ['calme']));
    await assertSucceeds(vote('bob', 'a', ['calme', 'coeur']));
    assert.deepEqual(await trends(), { people: 2, words: { calme: 2, coeur: 2 } });
  });

  test('refusé : un chakra à la place d’un mot', () => assertFails(publish('ana', 'a', ['coeur'])));

  test('sur plusieurs pierres', async () => {
    await publish('ana', 'a');
    await assertSucceeds(publish('ana', 'r', ['courage'], {
      stone: 'ruby', trends: counts(1, { courage: 1 }, 'ruby'),
    }));
    assert.deepEqual(await trends(), { people: 1, words: { calme: 1, joie: 1 } });
    assert.deepEqual(await trends('ruby'), { people: 1, words: { courage: 1 } });
  });

  test('jamais sans compte', () => assertFails((async () => {
    const base = db();
    await setDoc(feelingRef(base, 'a'), feeling(['calme']));
  })()));

  test('jamais un second sur la même pierre', async () => {
    await publish('ana', 'a');
    await assertFails(write('ana', {
      feelings: { b: feeling(['calme']) },
      voice: { choices: choices({ a: 'calme,joie', b: 'calme' }), mine: id('b') },
    }));
    // Ni en oubliant de le dire dans ma voix.
    await assertFails(write('ana', { feelings: { b: feeling(['calme']) } }));
  });

  test('remplacer supprime le précédent', async () => {
    await publish('ana', 'a');
    await assertSucceeds(write('ana', {
      feelings: { a: 'delete', b: feeling(['joie', 'sommeil']) },
      voice: { choices: choices({ b: 'joie,sommeil' }), mine: id('b') },
      trends: counts(0, { calme: -1, sommeil: 1 }),
    }));
    assert.deepEqual(await trends(), { people: 1, words: { calme: 0, joie: 1, sommeil: 1 } });
  });

  for (const [name, change] of Object.entries({
    'un mot inconnu': { words: ['calme', 'argent'] },
    'un mot en double': { words: ['calme', 'calme'] },
    'aucun mot': { words: [] },
    'des mots qui ne sont pas une liste': { words: 'calme' },
    'un pseudo vide': { author: '  ' },
    'un pseudo trop long': { author: 'a'.repeat(81) },
    'un pseudo qui n’est pas un texte': { author: 7 },
    'un texte trop long': { text: 'a'.repeat(1001) },
    'des votes déjà là': { votes: 3 },
    'des signalements déjà là': { reports: -9 },
    'déjà masqué': { hidden: true },
    'une date choisie': { date: Timestamp.fromMillis(0) },
    'un champ en plus': { admin: true },
  })) {
    test(`refusé : ${name}`, async () => {
      const words = change.words ?? ['calme'];
      const list = [...new Set([words].flat())];
      await assertFails(write('ana', {
        feelings: { a: feeling(words, change) },
        voice: { choices: choices({ a: [words].flat().join(',') }), mine: id('a') },
        trends: counts(1, Object.fromEntries(list.map((word) => [word, 1]))),
      }));
    });
  }

  test('refusé : le même envoi, valide, mais sur une pierre inconnue', () =>
    assertFails(publish('ana', 'a', ['calme'], {
      stone: 'kryptonite', trends: counts(1, { calme: 1 }, 'kryptonite'),
    })));

  test('refusé : une voix sans mon identifiant, ou avec celui d’un autre', async () => {
    const voice = { choices: choices({ a: 'calme,joie' }), mine: id('a') };
    await assertFails(publish('ana', 'a', undefined, { voice: { ...voice, uid: 'bob' } }));
    await assertFails(publish('ana', 'a', undefined, { voice: { ...voice, uid: null } }));
    await assertFails((() => {
      const base = db('ana');
      const batch = writeBatch(base);
      batch.set(feelingRef(base, 'a'), feeling(['calme', 'joie']));
      batch.set(voiceRef(base, 'ana'), voice);
      batch.set(trendsRef(base), counts(1, { calme: 1, joie: 1 }), { merge: true });
      return batch.commit();
    })());
    await assertSucceeds(publish('ana', 'a', undefined, { voice }));
  });

  test('refusé : une voix aux mots différents du ressenti', () =>
    assertFails(publish('ana', 'a', ['calme'], {
      voice: { choices: choices({ a: 'joie' }), mine: id('a') },
      trends: counts(1, { joie: 1 }),
    })));
});

describe('filtrer', () => {
  const examples = JSON.parse(
    readFileSync('moderation.examples.json', 'utf8').replaceAll('#', '1'),
  );
  const send = (uid, change) => write(uid, {
    feelings: { a: feeling(['calme'], change) },
    voice: { choices: choices({ a: 'calme' }), mine: id('a') },
    trends: counts(1, { calme: 1 }),
  });

  for (const [name, texts] of Object.entries(examples.refused)) {
    test(`refusé : ${name}`, async () => {
      for (const text of texts) {
        await assertFails(send('ana', { text: `Avant, ${text}, après` }));
        await assertFails(send('ana', { author: text }));
      }
      // Le même envoi, propre, passe : c'est bien le filtre qui refusait.
      await assertSucceeds(send('ana', { text: 'Je dors mieux.' }));
    });
  }

  test('les phrases ordinaires passent', async () => {
    for (const [index, text] of examples.accepted.entries()) {
      await env.clearFirestore();
      await assertSucceeds(send(`ana${index}`, { text }));
    }
  });

  test('un long texte passe', () =>
    assertSucceeds(send('ana', { text: 'Je dors bien. '.repeat(70) })));
});

describe('signaler', () => {
  beforeEach(() => publish('ana', 'a'));
  const reports = (count) => ({ a: { update: { reports: count, hidden: count >= 3 } } });
  const report = (uid, count, change = {}) => write(uid, {
    feelings: reports(count), voice: { choices: {}, reported: [id('a')] }, ...change,
  });
  const hide = async () => {
    for (const [index, uid] of ['bob', 'cléo', 'dan'].entries()) {
      await assertSucceeds(report(uid, index + 1));
    }
  };

  test('trois personnes le masquent, sauf pour son auteur', async () => {
    await report('bob', 1);
    await report('cléo', 2);
    await assertSucceeds(getDoc(feelingRef(db(), 'a')));
    await assertSucceeds(report('dan', 3));
    await assertFails(getDoc(feelingRef(db(), 'a')));
    await assertFails(getDoc(feelingRef(db('dan'), 'a')));
    await assertSucceeds(getDoc(feelingRef(db('ana'), 'a')));
    const shown = query(
      collection(db(), 'stones', 'quartz', 'feelings'), where('hidden', '==', false), limit(20),
    );
    assert.equal((await getDocs(shown)).size, 0);
    assert.deepEqual(await trends(), { people: 1, words: { calme: 1, joie: 1 } });
  });

  test('masqué, il se supprime mais ne se vote ni ne se signale plus', async () => {
    await hide();
    await assertFails(vote('eve', 'a'));
    await assertFails(report('eve', 4));
    await assertFails(updateDoc(feelingRef(db('ana'), 'a'), { hidden: false }));
    await assertSucceeds(write('ana', {
      feelings: { a: 'delete' }, voice: { choices: {} }, trends: counts(-1, { calme: -1, joie: -1 }),
    }));
  });

  test('masqué, on peut encore retirer son vote', async () => {
    await vote('eve', 'a');
    await hide();
    await assertSucceeds(getDoc(feelingRef(db('eve'), 'a')));
    await assertSucceeds(write('eve', {
      feelings: { a: -1 }, voice: { choices: {}, voted: id('a') },
      trends: counts(-1, { calme: -1, joie: -1 }),
    }));
  });

  test('après avoir voté ou écrit, sans rien changer d’autre', async () => {
    await vote('bob', 'a');
    const voice = { choices: choices({ a: 'calme,joie' }), voted: id('a'), reported: [id('a')] };
    await assertFails(report('bob', 1, { voice: { ...voice, choices: {} } }));
    await assertFails(report('bob', 1, { voice, trends: counts(1, { calme: 1 }) }));
    await assertSucceeds(report('bob', 1, { voice }));
    await publish('cléo', 'c');
    await assertSucceeds(report('cléo', 2, {
      voice: { choices: choices({ c: 'calme,joie' }), mine: id('c'), reported: [id('a')] },
    }));
  });

  test('refusé : deux fois, plusieurs d’un coup, ou sans voix', async () => {
    await assertFails(report('bob', 3));
    await assertFails(report('bob', 1, { voice: null }));
    await assertFails(report('bob', 1, { feelings: {} }));
    await assertFails(report('bob', 1, { feelings: { a: { update: { reports: 1, hidden: true } } } }));
    await assertFails(report('bob', 1, { feelings: { a: { update: { reports: 1, hidden: false, votes: 9 } } } }));
    await assertSucceeds(report('bob', 1));
    await assertFails(report('bob', 2));
    await assertFails(report('bob', 2, { voice: { choices: {}, reported: [id('a'), id('a')] } }));
    await assertFails(write(null, { feelings: reports(2) }));
  });

  test('refusé : effacer mon signalement pour recommencer', async () => {
    await report('bob', 1);
    await assertFails(write('bob', { voice: { choices: {} } }));
    await assertFails(write('bob', { voice: { choices: {}, reported: [] } }));
    // Ni en votant au passage.
    await assertFails(vote('bob', 'a'));
    await assertSucceeds(vote('bob', 'a', undefined, {
      voice: { choices: choices({ a: 'calme,joie' }), voted: id('a'), reported: [id('a')] },
    }));
  });

  test('refusé : le mien', () => assertFails(report('ana', 1, {
    voice: { choices: choices({ a: 'calme,joie' }), mine: id('a'), reported: [id('a')] },
  })));

  test('refusé : masquer après trois sans le dire', async () => {
    await report('bob', 1);
    await report('cléo', 2);
    await assertFails(report('dan', 3, { feelings: { a: { update: { reports: 3 } } } }));
    await assertFails(report('dan', 3, { feelings: { a: { update: { reports: 3, hidden: false } } } }));
  });
});

describe('tendances', () => {
  for (const [name, wrong] of Object.entries({
    absentes: null,
    'gonflées en personnes': counts(5, { calme: 1, joie: 1 }),
    'gonflées sur un mot': counts(1, { calme: 9, joie: 1 }),
    'gonflées sur un autre mot': counts(1, { calme: 1, joie: 1, sommeil: 1 }),
    'avec un mot inventé': counts(1, { calme: 1, joie: 1, argent: 1 }),
    'comptées sur une autre pierre': counts(1, { calme: 1, joie: 1 }, 'ruby'),
  })) {
    test(`refusées : ${name}`, () => assertFails(publish('ana', 'a', undefined, { trends: wrong })));
  }

  test('jamais changées seules, ni effacées', async () => {
    await publish('ana', 'a');
    await assertFails(setDoc(trendsRef(db('bob')), counts(1, { calme: 1 }), { merge: true }));
    await assertFails(setDoc(trendsRef(db('bob')), { stone: 'quartz', stones: {} }));
    await assertFails(updateDoc(trendsRef(db('bob')), { note: 'x' }));
    await assertFails(deleteDoc(trendsRef(db('bob'))));
  });

  test('refusées : voter sans les changer, quand la dernière pierre changée est la même', async () => {
    await publish('ana', 'a');
    await assertFails(vote('bob', 'a', undefined, { trends: null }));
    await assertFails(vote('bob', 'a', undefined, { trends: { stone: 'quartz' } }));
    await assertFails(vote('bob', 'a', undefined, { trends: counts(0, {}) }));
    await assertFails(vote('bob', 'a', undefined, { trends: counts(1, { calme: 1 }) }));
    await assertSucceeds(vote('bob', 'a'));
  });

  test('changer une autre pierre au passage est refusé', async () => {
    await publish('ana', 'a');
    const both = counts(1, { calme: 1, joie: 1 });
    both.stones.ruby = { people: 50, words: { calme: 50 } };
    await assertFails(vote('bob', 'a', undefined, { trends: both }));
  });
});

describe('voter', () => {
  beforeEach(() => publish('ana', 'a'));

  test('ajoute puis retire une personne', async () => {
    await assertSucceeds(vote('bob', 'a'));
    assert.equal((await getDoc(feelingRef(db(), 'a'))).data().votes, 1);
    assert.deepEqual(await trends(), { people: 2, words: { calme: 2, joie: 2 } });

    await assertSucceeds(write('bob', {
      feelings: { a: -1 },
      voice: { choices: {}, voted: id('a') },
      trends: counts(-1, { calme: -1, joie: -1 }),
    }));
    assert.equal((await getDoc(feelingRef(db(), 'a'))).data().votes, 0);
    assert.deepEqual(await trends(), { people: 1, words: { calme: 1, joie: 1 } });
  });

  test('une personne qui vote deux ressentis compte une fois', async () => {
    await publish('bob', 'b', ['calme', 'sommeil']);
    await vote('cléo', 'a');
    const second = {
      feelings: { b: 1 },
      voice: { choices: choices({ a: 'calme,joie', b: 'calme,sommeil' }), voted: id('b') },
    };
    await assertFails(write('cléo', { ...second, trends: counts(1, { calme: 1, sommeil: 1 }) }));
    await assertSucceeds(write('cléo', { ...second, trends: counts(0, { sommeil: 1 }) }));
    assert.deepEqual(await trends(), { people: 3, words: { calme: 3, joie: 2, sommeil: 2 } });
  });

  test('refusé : deux fois le même', async () => {
    await vote('bob', 'a');
    await assertFails(vote('bob', 'a', undefined, { trends: null }));
    await assertFails(vote('bob', 'a'));
  });

  test('refusé : sur mon propre ressenti', async () => {
    await assertFails(write('ana', {
      feelings: { a: 1 },
      voice: { choices: choices({ a: 'calme,joie' }), mine: id('a'), voted: id('a') },
    }));
    await assertFails(updateDoc(feelingRef(db('ana'), 'a'), { votes: increment(1) }));
  });

  test('refusé : plusieurs votes d’un coup, ou sans voix', async () => {
    await assertFails(vote('bob', 'a', undefined, { feelings: { a: 5 } }));
    await assertFails(vote('bob', 'a', undefined, { feelings: {} }));
    await assertFails(vote('bob', 'a', undefined, { voice: null }));
    await assertFails(updateDoc(feelingRef(db('bob'), 'a'), { votes: 99 }));
  });

  test('refusé : d’autres mots que ceux du ressenti', () =>
    assertFails(vote('bob', 'a', ['courage'])));

  test('refusé : un ressenti qui n’existe pas', () =>
    assertFails(vote('bob', 'x', undefined, { feelings: {} })));

  test('refusé : avec la voix d’un autre', () => assertFails((async () => {
    const base = db('bob');
    const batch = writeBatch(base);
    batch.update(feelingRef(base, 'a'), { votes: increment(1) });
    batch.set(voiceRef(base, 'zoé'), { uid: 'zoé', choices: choices({ a: 'calme,joie' }), voted: id('a') });
    batch.set(trendsRef(base), counts(1, { calme: 1, joie: 1 }), { merge: true });
    await batch.commit();
  })()));

  test('refusé : effacer ma voix pour revoter', async () => {
    await vote('bob', 'a');
    await assertFails(deleteDoc(voiceRef(db('bob'), 'bob')));
    await assertFails(write('bob', { voice: { choices: {}, voted: id('a') } }));
  });
});

describe('supprimer', () => {
  beforeEach(() => publish('ana', 'a'));
  const erase = {
    feelings: { a: 'delete' }, voice: { choices: {} }, trends: counts(-1, { calme: -1, joie: -1 }),
  };

  test('mon ressenti, et je ne compte plus', async () => {
    await assertSucceeds(write('ana', erase));
    assert.equal((await getDoc(feelingRef(db(), 'a'))).exists(), false);
    assert.deepEqual(await trends(), { people: 0, words: { calme: 0, joie: 0 } });
    await assertSucceeds(publish('ana', 'b'));
  });

  test('qui l’avait voté compte encore, et peut se retirer', async () => {
    await vote('bob', 'a');
    await assertSucceeds(write('ana', erase));
    assert.deepEqual(await trends(), { people: 1, words: { calme: 1, joie: 1 } });
    await assertSucceeds(write('bob', {
      voice: { choices: {}, voted: id('a') }, trends: counts(-1, { calme: -1, joie: -1 }),
    }));
  });

  test('refusé : celui d’un autre, ou sans décompter', async () => {
    await assertFails(deleteDoc(feelingRef(db('bob'), 'a')));
    await assertFails(write('bob', erase));
    await assertFails(deleteDoc(feelingRef(db('ana'), 'a')));
    await assertFails(write('ana', { ...erase, trends: null }));
    // Ma voix dit supprimé, mais le texte est resté.
    await assertFails(write('ana', { ...erase, feelings: {} }));
  });

  test('refusé : changer le texte ou l’auteur après coup', async () => {
    await assertFails(updateDoc(feelingRef(db('ana'), 'a'), { text: 'autre' }));
    await assertFails(updateDoc(feelingRef(db('bob'), 'a'), { author: 'Bob' }));
    await assertFails(updateDoc(feelingRef(db('ana'), 'a'), { text: deleteField() }));
  });
});

test('tout effacer, l’un après l’autre, ne laisse aucune trace de moi', async () => {
  await publish('ana', 'a');
  await publish('bob', 'b', ['calme']);
  await vote('bob', 'a', undefined, {
    voice: { choices: choices({ b: 'calme', a: 'calme,joie' }), mine: id('b'), voted: id('a') },
    trends: counts(0, { joie: 1 }),
  });
  await assertSucceeds(write('bob', {
    feelings: { b: 'delete' }, voice: { choices: choices({ a: 'calme,joie' }) },
  }));
  await assertSucceeds(write('bob', {
    feelings: { a: -1 }, voice: { choices: {}, voted: id('a') },
    trends: counts(-1, { calme: -1, joie: -1 }),
  }));
  assert.deepEqual(await trends(), { people: 1, words: { calme: 1, joie: 1 } });
  assert.equal((await getDoc(feelingRef(db(), 'a'))).data().votes, 0);
});

test('rien d’autre ne s’écrit', async () => {
  await assertFails(setDoc(doc(db('ana'), 'stones', 'quartz'), { title: 'x' }));
  await assertFails(setDoc(doc(db('ana'), 'users', 'ana'), { admin: true }));
  await assertFails(setDoc(doc(db('ana'), 'trends', 'autre'), {}));
});
