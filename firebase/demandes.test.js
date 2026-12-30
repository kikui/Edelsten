// Les règles des pierres demandées (requests, supporters), sur l'émulateur : `npm test`.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  collection, deleteDoc, doc, getDoc, getDocs, increment, limit, orderBy, query, serverTimestamp, setDoc,
  setLogLevel, updateDoc, where, writeBatch,
} from 'firebase/firestore';

setLogLevel('silent');

const examples = JSON.parse(readFileSync('requests.examples.json', 'utf8'));

let env;
before(async () => {
  env = await initializeTestEnvironment({
    // Un projet à part : les fichiers de tests se lancent en même temps
    projectId: 'demo-edelsten-demandes',
    firestore: { rules: readFileSync('firestore.rules', 'utf8') },
  });
});
beforeEach(() => env.clearFirestore());
after(() => env.cleanup());

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();
const ref = (base, id = 'lazulite') => doc(base, 'requests', id);
const mineRef = (base, uid) => doc(base, 'supporters', uid);
const fresh = (name = 'Lazulite', extra = {}) => ({
  name, date: serverTimestamp(), supports: 1, reports: 0, hidden: false, ...extra,
});

/** Un envoi de l'appli : `request` change la demande `id`, `mine` remplace mes soutiens. */
function write(uid, { id = 'lazulite', request, mine }) {
  const base = db(uid);
  const batch = writeBatch(base);
  if (request === 'delete') batch.delete(ref(base, id));
  else if (request?.name) batch.set(ref(base, id), request);
  else if (request) batch.update(ref(base, id), request);
  if (mine) batch.set(mineRef(base, uid), { supported: [], reported: [], last: id, ...mine });
  return batch.commit();
}
const ask = (uid, change = {}) => write(uid, { request: fresh(), mine: { supported: ['lazulite'] }, ...change });
const support = (uid, change = {}) =>
  write(uid, { request: { supports: increment(1) }, mine: { supported: ['lazulite'] }, ...change });
const withdraw = (uid, change = {}) => write(uid, { request: { supports: increment(-1) }, mine: {}, ...change });
const report = (uid, reports, change = {}) =>
  write(uid, { request: { reports, hidden: reports >= 3 }, mine: { reported: ['lazulite'] }, ...change });
const hide = async () => {
  for (const [i, uid] of ['r1', 'r2', 'r3'].entries()) await report(uid, i + 1);
};
const read = async () => {
  let data;
  await env.withSecurityRulesDisabled(async (context) => { data = (await getDoc(ref(context.firestore()))).data(); });
  return data;
};

describe('lire', () => {
  test('les demandes sont publiques, une liste limitée et sans les masquées', async () => {
    await ask('ana');
    await assertSucceeds(getDoc(ref(db())));
    const all = collection(db(), 'requests');
    const shown = query(all, where('hidden', '==', false), orderBy('supports', 'desc'), orderBy('date', 'desc'));
    assert.equal((await assertSucceeds(getDocs(query(shown, limit(20))))).size, 1);
    await assertFails(getDocs(query(shown, limit(21))));
    await assertFails(getDocs(query(all, limit(20))));
  });

  test('mes soutiens, par moi seul', async () => {
    await ask('ana');
    await assertSucceeds(getDoc(mineRef(db('ana'), 'ana')));
    await assertFails(getDoc(mineRef(db('bob'), 'ana')));
    await assertFails(getDoc(mineRef(db(), 'ana')));
    await assertFails(getDocs(query(collection(db('ana'), 'supporters'), limit(1))));
  });
});

describe('demander', () => {
  test('un nom, sans compte refusé', async () => {
    await assertSucceeds(ask('ana'));
    const base = db();
    await assertFails(setDoc(ref(base, 'scapolite'), fresh('Scapolite')));
  });

  for (const [name, id] of Object.entries(examples.names)) {
    test(`« ${name} » a l'identifiant ${id}, et lui seul`, async () => {
      await assertFails(ask('ana', { id: `${id}x`, request: fresh(name), mine: { supported: [`${id}x`] } }));
      await assertSucceeds(ask('ana', { id, request: fresh(name), mine: { supported: [id] } }));
    });
  }

  test('refusés : les noms des exemples', async () => {
    const idOf = (name) => name.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/-$/, '');
    for (const name of examples.refused) {
      const id = idOf(name) || 'x';
      await assertFails(ask('ana', { id, request: fresh(name), mine: { supported: [id] } }));
    }
  });

  test('refusé : un compte de départ, un champ ou une date inventés', async () => {
    for (const extra of [{ supports: 2 }, { reports: 1 }, { hidden: true }, { author: 'Ana' }, { date: new Date(0) }]) {
      await assertFails(ask('ana', { request: fresh('Lazulite', extra) }));
    }
  });

  test('refusé : sans le dire dans mes soutiens, ou l’inverse', async () => {
    await assertFails(ask('ana', { mine: undefined }));
    await assertFails(ask('ana', { mine: {} }));
    await assertFails(ask('ana', { request: undefined }));
  });

  test('refusé : remplacer une demande qui existe', async () => {
    await ask('ana');
    await support('cleo');
    await assertFails(ask('bob'));
    await assertFails(ask('bob', { request: fresh('LAZULITE') }));
  });

  test('dix au plus', async () => {
    const letters = [...'abcdefghijk'];
    const supported = [];
    for (const letter of letters.slice(0, 10)) {
      supported.push(`pierre-${letter}`);
      await assertSucceeds(ask('ana', { id: `pierre-${letter}`, request: fresh(`Pierre ${letter}`), mine: { supported } }));
    }
    await assertFails(ask('ana', { id: 'pierre-k', request: fresh('Pierre k'), mine: { supported: [...supported, 'pierre-k'] } }));
  });
});

describe('soutenir', () => {
  beforeEach(() => ask('ana'));

  test('ajoute une personne, puis la retire', async () => {
    await assertSucceeds(support('bob'));
    assert.equal((await read()).supports, 2);
    await assertSucceeds(withdraw('bob'));
    assert.equal((await read()).supports, 1);
  });

  test('refusé : deux fois, de deux, ou sans mes soutiens', async () => {
    await assertFails(support('bob', { request: { supports: increment(2) } }));
    await assertFails(support('bob', { mine: undefined }));
    await assertFails(support('bob', { request: undefined }));
    await support('bob');
    await assertFails(support('bob'));
    await assertFails(support('bob', { mine: { supported: ['lazulite', 'lazulite'] } }));
  });

  test('refusé : effacer mes soutiens pour recommencer, ou écrire ceux d’un autre', async () => {
    await assertFails(deleteDoc(mineRef(db('ana'), 'ana')));
    await assertFails(setDoc(mineRef(db('bob'), 'ana'), { supported: [], reported: [], last: 'lazulite' }));
  });

  test('refusé : en ajouter ou en perdre une autre au passage', async () => {
    await assertFails(support('bob', { mine: { supported: ['scapolite', 'lazulite'] } }));
    await assertFails(support('bob', { mine: { supported: ['lazulite'], reported: ['scapolite'] } }));
    await assertFails(support('bob', { mine: { supported: ['lazulite'], extra: 1 } }));
  });

  test('refusé : changer le nom ou la date', async () => {
    await assertFails(updateDoc(ref(db('ana')), { name: 'Autre' }));
    await assertFails(support('bob', { request: { supports: increment(1), date: serverTimestamp() } }));
  });

  test('la dernière personne la supprime ; pas avant, ni à zéro', async () => {
    await support('bob');
    await assertFails(withdraw('bob', { request: 'delete' }));
    await assertSucceeds(withdraw('bob'));
    await assertFails(withdraw('ana'));
    await assertFails(write('bob', { request: 'delete' }));
    await assertFails(write('ana', { request: 'delete' }));
    await assertSucceeds(withdraw('ana', { request: 'delete' }));
    assert.equal(await read(), undefined);
    await assertSucceeds(ask('bob'));
  });

  test('refusé : retirer mon soutien sans décompter', () => assertFails(withdraw('ana', { request: undefined })));

  test('effacée à la main, mon soutien se retire encore', async () => {
    await env.withSecurityRulesDisabled((context) => deleteDoc(ref(context.firestore())));
    await assertSucceeds(withdraw('ana', { request: undefined }));
  });
});

describe('signaler', () => {
  beforeEach(() => ask('ana'));

  test('trois personnes la masquent, sauf pour qui la demande', async () => {
    await assertSucceeds(report('bob', 1));
    await assertSucceeds(report('cleo', 2));
    await assertFails(report('dan', 3, { request: { reports: 3 } }));
    await assertSucceeds(report('dan', 3));
    assert.equal((await read()).hidden, true);
    await assertSucceeds(getDoc(ref(db('ana'))));
    await assertFails(getDoc(ref(db('eve'))));
    await assertFails(getDoc(ref(db())));
  });

  test('masquée, on ne la soutient ni ne la signale plus, et elle ne se supprime pas', async () => {
    await hide();
    await assertFails(support('eve'));
    await assertFails(ask('eve'));
    await assertFails(report('eve', 4));
    await assertFails(withdraw('ana', { request: 'delete' }));
    await assertSucceeds(withdraw('ana'));
    assert.equal((await read()).supports, 0);
    await assertFails(ask('ana'));
  });

  test('refusé : deux fois, la mienne, sans le garder, ou en l’oubliant ensuite', async () => {
    await assertFails(report('ana', 1, { mine: { supported: ['lazulite'], reported: ['lazulite'] } }));
    await assertFails(report('bob', 1, { mine: undefined }));
    await assertFails(report('bob', 3));
    await report('bob', 1);
    await assertFails(report('bob', 2));
    await assertFails(report('bob', 2, { mine: { reported: ['lazulite', 'lazulite'] } }));
    await assertFails(write('bob', { mine: {} }));
    await assertFails(support('bob', { mine: { supported: ['lazulite'], reported: ['lazulite'] } }));
  });

  test('refusé : démasquer', async () => {
    await hide();
    await assertFails(updateDoc(ref(db('ana')), { hidden: false }));
  });
});
