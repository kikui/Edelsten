// tool/noms.mjs, sans réseau : un autre nom doit être écrit dans une page qui l'affirme. Pages et noms inventés.
import assert from 'node:assert/strict';
import { test } from 'node:test';

import { says, unsaid } from '../tool/noms.mjs';

test('un nom se reconnaît sans accent ni mise en forme, au pluriel aussi, mais en mots entiers', () => {
  assert.ok(says("Dite '''pierre de [[Lune (astre)|lune]]''' ou œil-d’ange.", 'Pierre de lune'));
  assert.ok(says('les Pierres de foudre', 'Pierre de foudre'));
  assert.ok(says('un œil-d’ange', 'Œil d’ange'));
  assert.ok(says("''Pierre'' {{sc|filante.}}", 'Pierre filante'));
  assert.ok(!says('la jadéite', 'Jade'));
  assert.ok(!says('pierre de la lune', 'Pierre de lune'));
});

test('seules comptent les pages qui affirment les autres noms', () => {
  const pages = { a: 'aussi appelée blende', b: 'dite fausse galène' };
  const stone = {
    otherNames: ['Blende', 'Fausse galène'],
    sources: [{ url: 'a', fields: ['otherNames'] }, { url: 'b', fields: ['colors'] }],
  };
  assert.deepEqual(unsaid(stone, (url) => pages[url]), ['Fausse galène']);
  assert.deepEqual(unsaid({ sources: [] }, () => ''), []);
});
