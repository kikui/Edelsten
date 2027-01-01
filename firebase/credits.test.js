// tool/credits.mjs, sans réseau : ce que Commons répond d'une photo, comparé à ce que le catalogue en dit.
import assert from 'node:assert/strict';
import { test } from 'node:test';

import { licenseOf, problems, textOf, titleOf } from '../tool/credits.mjs';

const picture = { author: 'Jeanne Martin', license: 'CC BY 4.0' };

const page = (metadata, categories = []) => ({
  imageinfo: [{ extmetadata: Object.fromEntries(Object.entries(metadata).map(([key, value]) => [key, { value }])) }],
  categories: categories.map((title) => ({ title })),
});

const right = { Artist: '<a href="#">Jeanne Martin</a>', LicenseShortName: 'CC BY 4.0' };

test('le nom du fichier se lit dans l’adresse de sa page', () => {
  assert.equal(titleOf('https://commons.wikimedia.org/wiki/File:B%C3%A9ryl_var._%28Muzo%29,_2.jpg'),
    'File:Béryl var. (Muzo), 2.jpg');
});

test('un champ de Commons se lit sans son HTML ni ce qu’il cache', () => {
  assert.equal(textOf('<div>Jeanne<br>Martin</div><span style="display: none">x</span> &amp; fils'), 'Jeanne Martin & fils');
  assert.equal(licenseOf('Public domain'), 'Domaine public');
});

test('une photo dont l’auteur et la licence concordent n’a rien à regarder', () => {
  assert.deepEqual(problems(picture, page(right)), []);
  // « (photo recadrée) » est à nous, et la casse ou les accents ne comptent pas.
  assert.deepEqual(problems({ ...picture, author: 'Jéanne MARTIN (photo recadrée)' }, page(right)), []);
});

test('une photo disparue, une autre licence, un autre auteur se voient', () => {
  assert.deepEqual(problems(picture, { missing: true }), ['la photo n’est plus sur Commons']);
  assert.deepEqual(problems(picture, page({ Artist: 'Paul', LicenseShortName: 'CC BY-SA 4.0' })), [
    'licence « CC BY 4.0 », Commons dit « CC BY-SA 4.0 »',
    'auteur « Jeanne Martin », Commons dit « Paul »',
  ]);
  // Sans auteur donné, rien ne se déduit d'un champ vide.
  assert.deepEqual(problems(picture, page({ LicenseShortName: 'CC BY 4.0' })), ['auteur « Jeanne Martin », Commons dit « rien »']);
});

test('le crédit demandé par la page s’écrit tel quel, sans la licence', () => {
  const asked = page({ ...right, Artist: 'J. M.', Attribution: 'Jeanne Martin, example.org – CC-BY-SA-3.0' });
  assert.deepEqual(problems({ ...picture, author: 'Jeanne Martin, example.org' }, asked), []);
  assert.deepEqual(problems(picture, asked), ['auteur « Jeanne Martin », crédit demandé « Jeanne Martin, example.org »']);
});

test('une page contestée se signale', () => {
  assert.deepEqual(problems(picture, page(right, ['Category:Deletion requests January 2027', 'Category:Quartz'])),
    ['Category:Deletion requests January 2027']);
});
