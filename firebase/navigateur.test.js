// Le compte des lectures de l'essai dans un navigateur (navigateur.js), sur des réponses comme celles de l'émulateur. Sans émulateur.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { listenCounter, listenSession } from './navigateur.js';

const framed = (...messages) => {
  const text = JSON.stringify(messages);
  return `${text.length}\n${text}`;
};
const added = [1, [{ targetChange: { targetChangeType: 'ADD', targetIds: [1002] } }]];
const document = (number, target = 1002) => [number, [{ documentChange: { document: { name: 'trends/all' }, targetIds: [target] } }]];

/** Une session, dont chaque flux s'ouvre par `open`. */
function session() {
  const state = listenSession();
  const counted = { extra: 0 };
  return { counted, open: () => listenCounter((count) => { counted.extra += count; }, state) };
}

test('le premier document est déjà compté avec la demande, les suivants en plus', () => {
  const { counted, open } = session();
  open()(Buffer.from(framed(added, document(2), document(3), document(4))));
  assert.equal(counted.extra, 2);
});

test('un flux abandonné puis rouvert renvoie les mêmes messages : rien de plus', () => {
  const { counted, open } = session();
  open()(Buffer.from(framed(added, document(2))));
  open()(Buffer.from(framed(added, document(2), [3, ['noop']])));
  assert.equal(counted.extra, 0);
});

test('ce que le flux rouvert apporte de nouveau compte', () => {
  const { counted, open } = session();
  open()(Buffer.from(framed(added, document(2))));
  open()(Buffer.from(framed(added, document(2), document(3), document(4, 1004))));
  assert.equal(counted.extra, 1);
});

test('un flux coupé au milieu d’un message, puis rouvert', () => {
  const { counted, open } = session();
  const whole = framed(added, document(2), document(3));
  open()(Buffer.from(whole.slice(0, 60)));
  const again = open();
  again(Buffer.from(whole.slice(0, 90)));
  again(Buffer.from(whole.slice(90)));
  assert.equal(counted.extra, 1);
});

test('la réponse à un envoi, sans documents, ne compte pas', () => {
  const { counted, open } = session();
  open()(Buffer.from('7\n[1,5,7]'));
  open()(Buffer.from(framed([0, ['c', 'session', '', 8, 12, 30000]])));
  assert.equal(counted.extra, 0);
});
