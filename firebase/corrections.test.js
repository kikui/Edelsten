// Les règles des corrections de fiches, essayées sur l'émulateur : `npm test`.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import {
  assertFails, assertSucceeds, initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection, collectionGroup, deleteDoc, doc, getDoc, getDocs, increment, limit, orderBy, query, serverTimestamp,
  setDoc, setLogLevel, startAfter, Timestamp, updateDoc, where, writeBatch,
} from 'firebase/firestore';

setLogLevel('silent');

let env;
before(async () => {
  env = await initializeTestEnvironment({
    // Pas le projet de firestore.test.js : les deux fichiers tournent en même temps.
    projectId: 'demo-edelsten-corrections',
    firestore: { rules: readFileSync('firestore.rules', 'utf8') },
  });
});
beforeEach(() => env.clearFirestore());
after(() => env.cleanup());

const db = (uid) =>
  (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();
const id = (name) => name.padEnd(20, '0');
const correctionRef = (base, name, stone = 'quartz') =>
  doc(base, 'stones', stone, 'corrections', id(name));
const reviewRef = (base, uid, stone = 'quartz') => doc(base, 'stones', stone, 'reviews', uid);

const page = 'https://fr.wikipedia.org/wiki/Quartz';
const correction = (extra = {}) => ({
  field: 'hardness', value: '7', source: page, author: 'Essai', date: serverTimestamp(),
  approvals: 0, reports: 0, hidden: false, ...extra,
});
const review = ({ mine = {}, approved = [], reported = [], last }) => ({
  mine: Object.fromEntries(Object.entries(mine).map(([field, name]) => [field, id(name)])),
  approved: approved.map(id), reported: reported.map(id), last: id(last),
});

/** Une écriture de l'appli ; `change` : nom → document entier, `update` ou 'delete'. */
function write(uid, change, mine, stone = 'quartz') {
  const base = db(uid);
  const batch = writeBatch(base);
  for (const [name, data] of Object.entries(change)) {
    const ref = correctionRef(base, name, stone);
    if (data === 'delete') batch.delete(ref);
    else if ('update' in data) batch.update(ref, data.update);
    else batch.set(ref, data);
  }
  if (mine) batch.set(reviewRef(base, uid ?? 'x', stone), { uid, ...review(mine) });
  return batch.commit();
}
const propose = (uid, name, extra = {}, stone) =>
  write(uid, { [name]: correction(extra) }, { mine: { [extra.field ?? 'hardness']: name }, last: name }, stone);
const by = (count) => ({ update: { approvals: increment(count) } });
const approve = (uid, name) => write(uid, { [name]: by(1) }, { approved: [name], last: name });
const reported = (count) => ({ update: { reports: count, hidden: count >= 3 } });
const report = (uid, name, count, mine = {}) =>
  write(uid, { [name]: reported(count) }, { reported: [name], last: name, ...mine });
const read = async (name) => (await getDoc(correctionRef(db(), name))).data();

describe('lire', () => {
  test('les corrections sont publiques, en listes limitées', async () => {
    await propose('ana', 'a');
    await assertSucceeds(getDoc(correctionRef(db(), 'a')));
    const all = collection(db(), 'stones', 'quartz', 'corrections');
    const shown = query(all, where('hidden', '==', false), orderBy('approvals', 'desc'), orderBy('date', 'desc'));
    assert.equal((await assertSucceeds(getDocs(query(shown, limit(30))))).size, 1);
    await assertFails(getDocs(query(shown, limit(31))));
    await assertFails(getDocs(query(all, limit(20))));
  });

  test('celles à approuver, sur toutes les pierres, dix au plus', async () => {
    await propose('ana', 'a');
    await propose('ana', 'r', {}, 'ruby');
    await propose('bob', 'b');
    await propose('cléo', 'c');
    for (const [index, uid] of ['dan', 'eve', 'fay'].entries()) {
      await approve(uid, 'b');
      await report(uid, 'c', index + 1, { approved: ['b'] });
    }
    // La requête de l'accueil, sans compte.
    const pending = (count, ...filters) => query(
      collectionGroup(db(), 'corrections'), ...filters,
      where('approvals', 'in', [0, 1, 2]), orderBy('date', 'desc'), limit(count),
    );
    const visible = where('hidden', '==', false);
    const found = await assertSucceeds(getDocs(pending(10, visible)));
    assert.deepEqual(found.docs.map((correction) => correction.ref.path), [
      `stones/ruby/corrections/${id('r')}`, `stones/quartz/corrections/${id('a')}`,
    ]);
    await assertFails(getDocs(pending(11, visible)));
    await assertFails(getDocs(pending(10)));
  });

  test('les autres noms approuvés, sur toutes les pierres, cent au plus', async () => {
    const names = (count, ...filters) => getDocs(query(
      collectionGroup(db(), 'corrections'), ...filters,
      where('approvals', '>=', 3), orderBy('approvals', 'desc'), limit(count),
    ));
    const shown = where('hidden', '==', false);
    const named = where('field', '==', 'otherNames');
    await assertSucceeds(names(100, shown, named));
    await assertFails(names(101, shown, named));
    await assertFails(names(100, named));
    // Les autres données restent à dix.
    await assertFails(names(11, shown));
    await assertFails(names(11, shown, where('field', '==', 'hardness')));
  });

  test('les plus anciennes : la suite de la même liste, dix au plus', async () => {
    await env.withSecurityRulesDisabled(async (context) => {
      for (let i = 0; i < 13; i++) {
        // Deux par deux au même instant : le curseur ne doit en sauter aucune.
        await setDoc(correctionRef(context.firestore(), `s${i}`, i % 2 ? 'ruby' : 'quartz'), {
          ...correction(), date: new Date(Date.UTC(2026, 0, 1 + Math.floor(i / 2))),
        });
      }
    });
    const page = (count, ...after) => query(
      collectionGroup(db(), 'corrections'), where('hidden', '==', false),
      where('approvals', 'in', [0, 1, 2]), orderBy('date', 'desc'), ...after, limit(count),
    );
    const first = (await assertSucceeds(getDocs(page(10)))).docs;
    const last = first.at(-1);
    await assertFails(getDocs(page(11, startAfter(last))));
    // Supprimée entre-temps, la dernière lue garde sa place.
    await env.withSecurityRulesDisabled((context) => deleteDoc(doc(context.firestore(), last.ref.path)));
    const rest = (await assertSucceeds(getDocs(page(10, startAfter(last))))).docs;
    assert.equal(rest.length, 3);
    assert.equal(new Set([...first, ...rest].map((found) => found.ref.path)).size, 13);
  });

  test('un avis ne se lit que par le sien', async () => {
    await propose('ana', 'a');
    await assertSucceeds(getDoc(reviewRef(db('ana'), 'ana')));
    await assertFails(getDoc(reviewRef(db('bob'), 'ana')));
    await assertFails(getDoc(reviewRef(db(), 'ana')));
    await assertFails(getDocs(query(collection(db('ana'), 'stones', 'quartz', 'reviews'), limit(1))));
  });
});

describe('retrouver les miennes', () => {
  const reviews = (base, uid) => query(collectionGroup(base, 'reviews'), where('uid', '==', uid));

  test('mes avis sur toutes les pierres, jamais ceux des autres', async () => {
    await propose('ana', 'a');
    await propose('ana', 'r', {}, 'ruby');
    await approve('bob', 'a');
    const mine = await assertSucceeds(getDocs(reviews(db('ana'), 'ana')));
    assert.deepEqual(mine.docs.map((review) => review.ref.path).sort(), [
      'stones/quartz/reviews/ana', 'stones/ruby/reviews/ana',
    ]);
    await assertFails(getDocs(reviews(db('bob'), 'ana')));
    await assertFails(getDocs(reviews(db(), 'ana')));
    await assertFails(getDocs(query(collectionGroup(db('ana'), 'reviews'), limit(1))));
  });

  test('une correction que j’ai approuvée, même supprimée par son auteur', async () => {
    await propose('ana', 'a');
    await approve('bob', 'a');
    await write('ana', { a: 'delete' }, { last: 'a' });
    const gone = await assertSucceeds(getDoc(correctionRef(db('bob'), 'a')));
    assert.equal(gone.exists(), false);
  });
});

describe('proposer', () => {
  test('une par donnée et par personne', async () => {
    await assertSucceeds(propose('ana', 'a'));
    await assertSucceeds(propose('bob', 'b'));
    await assertSucceeds(write('ana', { c: correction({ field: 'colors', value: 'Blanc' }) }, {
      mine: { hardness: 'a', colors: 'c' }, last: 'c',
    }));
    await assertSucceeds(propose('ana', 'r', {}, 'ruby'));
    // Une seconde : à la place de la première, sans le dire, ou sous une autre donnée.
    await assertFails(write('ana', { d: correction() }, { mine: { hardness: 'd', colors: 'c' }, last: 'd' }));
    await assertFails(write('ana', { d: correction() }));
    await assertFails(write('ana', { d: correction() }, {
      mine: { hardness: 'a', colors: 'c', group: 'd' }, last: 'd',
    }));
    // Ni en remplaçant et supprimant d'un coup.
    await assertFails(write('ana', { a: 'delete', d: correction() }, {
      mine: { hardness: 'd', colors: 'c' }, last: 'd',
    }));
  });

  test('deux d’un coup sont refusées', () => assertFails(write('ana', {
    a: correction(), c: correction({ field: 'colors' }),
  }, { mine: { hardness: 'a', colors: 'c' }, last: 'a' })));

  test('jamais sans compte', () => assertFails(write(null, { a: correction() })));

  for (const [name, change] of Object.entries({
    'une donnée inconnue': { field: 'price' },
    'rien à lire': { value: '  ' },
    'un texte trop long': { value: 'a'.repeat(1001) },
    'un texte qui n’en est pas un': { value: 7 },
    'un pseudo vide': { author: ' ' },
    'un pseudo trop long': { author: 'a'.repeat(81) },
    'des approbations déjà là': { approvals: 3 },
    'des signalements déjà là': { reports: -9 },
    'déjà masquée': { hidden: true },
    'une date choisie': { date: Timestamp.fromMillis(0) },
    'un champ en plus': { admin: true },
    'une insulte': { value: 'Quel connard' },
    'un lien dans le texte': { value: 'va sur www.example' },
    'une adresse mail en pseudo': { author: 'lune@example.org' },
    'sans source': { source: '' },
    'une source qui n’est pas un texte': { source: 7 },
  })) {
    test(`refusé : ${name}`, async () => {
      await assertFails(propose('ana', 'a', change));
      await assertSucceeds(propose('ana', 'a'));
    });
  }

  test('sources acceptées et refusées, comme dans l’appli', async () => {
    const examples = JSON.parse(readFileSync('sources.examples.json', 'utf8'));
    for (const [index, source] of examples.accepted.entries()) {
      await assertSucceeds(propose(`ana${index}`, `a${index}`, { source }));
    }
    for (const source of examples.refused) await assertFails(propose('bob', 'b', { source }));
  });

  const photo = (extra = {}) => ({
    field: 'picture', value: 'Une photographe', license: 'CC BY-SA 4.0',
    source: 'https://commons.wikimedia.org/wiki/File:Quartz.jpg', ...extra,
  });

  test('une photo de Commons, une par personne, approuvée comme le reste', async () => {
    await assertSucceeds(propose('ana', 'a', photo()));
    await assertFails(write('ana', { b: correction(photo()) }, { mine: { picture: 'b' }, last: 'b' }));
    await assertSucceeds(write('ana', { c: correction() }, { mine: { picture: 'a', hardness: 'c' }, last: 'c' }));
    await assertSucceeds(approve('bob', 'a'));
    assert.equal((await read('a')).approvals, 1);
    await assertFails(updateDoc(correctionRef(db('ana'), 'a'), { license: 'CC0' }));
    for (const [index, uid] of ['cléo', 'dan', 'eve'].entries()) {
      await assertSucceeds(report(uid, 'a', index + 1));
    }
    await assertFails(getDoc(correctionRef(db(), 'a')));
    await assertSucceeds(write('ana', { a: 'delete' }, { mine: { hardness: 'c' }, last: 'a' }));
  });

  test('pages et licences de photo, comme dans l’appli', async () => {
    const examples = JSON.parse(readFileSync('commons.examples.json', 'utf8'));
    for (const [index, source] of examples.accepted.entries()) {
      await assertSucceeds(propose(`ana${index}`, `a${index}`, photo({ source })));
    }
    for (const [index, license] of examples.licenses.entries()) {
      await assertSucceeds(propose(`bob${index}`, `b${index}`, photo({ license })));
    }
    for (const source of examples.refused) await assertFails(propose('dan', 'd', photo({ source })));
    for (const license of examples.refusedLicenses) await assertFails(propose('dan', 'd', photo({ license })));
  });

  for (const [name, change] of Object.entries({
    'une licence qui n’est pas un texte': photo({ license: 4 }),
    'une page trop longue': photo({ source: `https://commons.wikimedia.org/wiki/File:${'a'.repeat(300)}.jpg` }),
    'sans auteur': photo({ value: ' ' }),
    'un lien comme auteur': photo({ value: 'www.example' }),
    'une insulte comme auteur': photo({ value: 'Connard' }),
    'une licence sur une donnée': { license: 'CC0' },
    'une page de Commons pour une donnée': { source: photo().source },
  })) test(`refusé : ${name}`, () => assertFails(propose('ana', 'a', change)));

  test('refusé : une photo sans licence', () => {
    const { license, ...rest } = photo();
    return assertFails(propose('ana', 'a', rest));
  });

  test('un autre nom : des lettres, des espaces, des tirets, de 2 à 40', async () => {
    const name = (uid, value, extra = {}) => propose(uid, uid, { field: 'otherNames', value, ...extra });
    for (const [i, value] of ['Or', 'Craie de Briançon', "Spath d'Islande", 'Œil-de-faucon', 'a'.repeat(40)].entries()) {
      await assertSucceeds(name(`ok${i}`, value));
    }
    for (const [i, value] of [
      'a', 'a'.repeat(41), ' Rubis', 'Spath d’Islande', 'Rubis ★', 'www.exemple.com', 'connard',
    ].entries()) {
      await assertFails(name(`ko${i}`, value));
    }
    await assertFails(name('ana', 'Escarboucle', { source: 'https://boutique.example/x' }));
  });

  test('refusé : une pierre inconnue', () => assertFails(propose('ana', 'a', {}, 'kryptonite')));

  test('refusé : un avis sans correction, ou au nom d’un autre', async () => {
    await assertFails(write('ana', {}, { mine: { hardness: 'a' }, last: 'a' }));
    const base = db('ana');
    await assertFails(setDoc(reviewRef(base, 'bob'), { uid: 'bob', ...review({ last: 'a' }) }));
    await assertFails(setDoc(reviewRef(base, 'ana'), { uid: 'bob', ...review({ last: 'a' }) }));
  });
});

describe('approuver', () => {
  beforeEach(() => propose('ana', 'a'));

  test('ajoute puis retire une personne', async () => {
    await assertSucceeds(approve('bob', 'a'));
    await assertSucceeds(approve('cléo', 'a'));
    assert.equal((await read('a')).approvals, 2);
    await assertSucceeds(write('bob', { a: by(-1) }, { last: 'a' }));
    assert.equal((await read('a')).approvals, 1);
  });

  test('plusieurs corrections, l’une après l’autre', async () => {
    await propose('bob', 'b');
    await approve('cléo', 'a');
    await assertSucceeds(write('cléo', { b: by(1) }, { approved: ['a', 'b'], last: 'b' }));
    await assertSucceeds(write('cléo', { a: by(-1) }, { approved: ['b'], last: 'a' }));
    await assertFails(write('dan', { a: by(1), b: by(1) }, { approved: ['a', 'b'], last: 'b' }));
  });

  test('refusé : deux fois, plusieurs d’un coup, ou sans avis', async () => {
    await assertFails(write('bob', { a: by(5) }, { approved: ['a'], last: 'a' }));
    await assertFails(write('bob', { a: by(1) }));
    await assertFails(write('bob', {}, { approved: ['a'], last: 'a' }));
    await assertFails(write(null, { a: by(1) }));
    await assertSucceeds(approve('bob', 'a'));
    await assertFails(approve('bob', 'a'));
    await assertFails(write('bob', { a: by(1) }, { approved: ['a', 'a'], last: 'a' }));
  });

  test('refusé : effacer mon avis pour recommencer', async () => {
    await approve('bob', 'a');
    await assertFails(deleteDoc(reviewRef(db('bob'), 'bob')));
    await assertFails(write('bob', {}, { last: 'a' }));
    await assertFails(write('bob', {}, { last: 'x' }));
  });

  test('refusé : la mienne', async () => {
    await assertFails(write('ana', { a: by(1) }, { mine: { hardness: 'a' }, approved: ['a'], last: 'a' }));
    await assertFails(write('ana', { a: by(1) }, { approved: ['a'], last: 'a' }));
  });

  test('refusé : une correction qui n’existe pas', () =>
    assertFails(write('bob', {}, { approved: ['x'], last: 'x' })));

  test('refusé : changer le texte ou la source après les approbations', async () => {
    await approve('bob', 'a');
    await assertFails(updateDoc(correctionRef(db('ana'), 'a'), { value: '3' }));
    await assertFails(updateDoc(correctionRef(db('ana'), 'a'), { source: `${page}_rose` }));
    await assertFails(write('cléo', { a: { update: { approvals: 2, value: '3' } } }, {
      approved: ['a'], last: 'a',
    }));
  });
});

describe('signaler', () => {
  beforeEach(() => propose('ana', 'a'));
  const hide = async () => {
    for (const [index, uid] of ['bob', 'cléo', 'dan'].entries()) {
      await assertSucceeds(report(uid, 'a', index + 1));
    }
  };

  test('trois personnes la masquent, sauf pour son auteur', async () => {
    await hide();
    await assertFails(getDoc(correctionRef(db(), 'a')));
    await assertFails(getDoc(correctionRef(db('dan'), 'a')));
    await assertSucceeds(getDoc(correctionRef(db('ana'), 'a')));
    await assertFails(approve('eve', 'a'));
    await assertFails(report('eve', 'a', 4));
    await assertFails(updateDoc(correctionRef(db('ana'), 'a'), { hidden: false }));
    await assertSucceeds(write('ana', { a: 'delete' }, { last: 'a' }));
  });

  test('après l’avoir approuvée ; masquée, l’approbation se retire encore', async () => {
    await approve('bob', 'a');
    await assertFails(report('bob', 'a', 1));
    await assertSucceeds(report('bob', 'a', 1, { approved: ['a'] }));
    await report('cléo', 'a', 2);
    await report('dan', 'a', 3);
    await assertSucceeds(getDoc(correctionRef(db('bob'), 'a')));
    await assertSucceeds(write('bob', { a: by(-1) }, { reported: ['a'], last: 'a' }));
  });

  test('refusé : deux fois, d’un coup, sans avis, ou la mienne', async () => {
    await assertFails(report('bob', 'a', 3));
    await assertFails(write('bob', { a: reported(1) }));
    await assertFails(write('bob', {}, { reported: ['a'], last: 'a' }));
    await assertFails(write('bob', { a: { update: { reports: 1, hidden: true } } }, { reported: ['a'], last: 'a' }));
    await assertFails(report('ana', 'a', 1, { mine: { hardness: 'a' } }));
    await assertSucceeds(report('bob', 'a', 1));
    await assertFails(report('bob', 'a', 2));
    // Ni en effaçant mon signalement, seul ou en approuvant.
    await assertFails(write('bob', {}, { last: 'a' }));
    await assertFails(approve('bob', 'a'));
  });
});

describe('supprimer', () => {
  beforeEach(() => propose('ana', 'a'));

  test('la mienne, puis en proposer une autre', async () => {
    await assertSucceeds(write('ana', { a: 'delete' }, { last: 'a' }));
    assert.equal(await read('a'), undefined);
    await assertSucceeds(propose('ana', 'b'));
  });

  test('qui l’avait approuvée peut encore se retirer', async () => {
    await approve('bob', 'a');
    await write('ana', { a: 'delete' }, { last: 'a' });
    await assertSucceeds(write('bob', {}, { last: 'a' }));
  });

  test('refusé : celle d’un autre, ou sans le dire', async () => {
    await assertFails(deleteDoc(correctionRef(db('bob'), 'a')));
    await assertFails(write('bob', { a: 'delete' }, { last: 'a' }));
    await assertFails(deleteDoc(correctionRef(db('ana'), 'a')));
    await assertFails(write('ana', {}, { last: 'a' }));
  });
});
