// tool/relire.mjs, sans réseau : le texte tiré d'une page, les passages repris d'elle, et un passage de l'outil sur un catalogue
// inventé dont les pages sont déjà là.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import { copiedRuns, pageName, toText } from '../tool/relire.mjs';

test('le texte d’une page garde l’infobox et perd styles et appels de note', () => {
  const html = '<style>.x{}</style><table><tr><th>Dureté</th><td>7&#160;&amp;&#x20;plus</td></tr></table>'
    + '<p>Une <a href="#">pierre</a><sup id="cite" class="reference"><a>[1]</a></sup> verte.</p>';
  const text = toText(html);
  assert.match(text, /Dureté \| +\| 7 & plus/);
  assert.match(text, /^Une pierre verte\.$/m);
  assert.doesNotMatch(text, /\[1\]|\.x|</);
});

test('cinq mots de suite sont repris, quatre non, et des suites qui se chevauchent n’en font qu’une', () => {
  const page = 'La pierre bleue, dit-on, protège les marins en mer. Elle est rare.';
  assert.deepEqual(copiedRuns('On dit que la pierre bleue dit on protège les marins.', page),
    ['la pierre bleue dit on protège les marins']);
  assert.deepEqual(copiedRuns('La pierre bleue dit la légende.', page), []);
  // Un mot entier, pas un bout : « mer » n'est pas « me ».
  assert.deepEqual(copiedRuns('protège les marins en me', page), []);
});

test('une page se nomme par sa langue et sa version, qui est obligatoire', () => {
  assert.equal(pageName('https://fr.wiktionary.org/w/index.php?title=agate&oldid=12'), 'fr-wikt-12.txt');
  assert.equal(pageName('https://fr.wikisource.org/w/index.php?title=Page%3AX.djvu%2F1&oldid=12'), 'fr-source-12.txt');
  assert.equal(pageName('https://de.wikipedia.org/w/index.php?title=Achat&oldid=34'), 'de-34.txt');
  assert.throws(() => pageName('https://fr.wikipedia.org/wiki/Agate'), /sans oldid/);
});

test('l’outil ne signale que ce qui vient d’une page en français, dans les fiches demandées', (t) => {
  const folder = mkdtempSync(join(tmpdir(), 'relire-'));
  t.after(() => rmSync(folder, { recursive: true }));
  const address = (language, version) => `https://${language}.wikipedia.org/w/index.php?title=X&oldid=${version}`;
  const stone = (id, description) => ({
    id,
    overview: 'Courte',
    ethymology: 'Du grec',
    description,
    histories: [{ title: 'Un titre', period: 'Jadis', description: 'one two three four five' }],
    sources: [{ url: address('fr', 1) }, { url: address('en', 2) }],
  });
  const catalog = join(folder, 'stones.json');
  writeFileSync(catalog, JSON.stringify([
    stone('avant', 'une très belle pierre verte'),
    stone('lue', 'Une très belle pierre verte.'),
  ]));
  writeFileSync(join(folder, 'fr-1.txt'), 'C’est une très belle pierre verte\n');
  writeFileSync(join(folder, 'en-2.txt'), 'one two three four five\n');

  const run = spawnSync(process.execPath,
    ['../tool/relire.mjs', '--de', '2', '--dossier', folder, '--catalogue', catalog], { encoding: 'utf8' });

  assert.equal(run.status, 0, run.stderr);
  assert.equal(run.stdout, `lue description : une très belle pierre verte\n1 fiches, pages dans ${folder}\n`);
});
