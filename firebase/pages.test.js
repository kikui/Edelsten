// tool/pages.mjs : la petite page de chaque pierre, dont une messagerie lit l'aperçu. Sur le vrai catalogue et ses vraies photos.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, test } from 'node:test';
import { pageOf } from '../tool/pages.mjs';

const site = 'https://pierres.example/';
const stones = JSON.parse(readFileSync('../assets/data/stones.json', 'utf8'));
const hashed = (stone) => `assets/${stone.pictures[0].file.replace('.jpg', '.0123abcd.jpg')}`;

const root = mkdtempSync(join(tmpdir(), 'pages-'));
after(() => rmSync(root, { recursive: true }));

/** Un site compilé : ses photos et leur liste ; [without] : une pierre dont la photo manque. */
function build(name, without) {
  const folder = join(root, name);
  mkdirSync(join(folder, 'assets/assets/images/stones'), { recursive: true });
  const kept = stones.filter(({ id }) => id !== without);
  for (const stone of kept) copyFileSync(`../${stone.pictures[0].file}`, join(folder, hashed(stone)));
  writeFileSync(join(folder, 'precache_manifest.json'), JSON.stringify({ entries: kept.map((stone) => ({ url: hashed(stone) })) }));
  return folder;
}
const run = (...args) => spawnSync(process.execPath, ['tool/pages.mjs', ...args], { cwd: '..', encoding: 'utf8' });

const folder = build('site');
const made = run(folder, site);
const page = (id) => readFileSync(join(folder, 'pierre', `${id}.html`), 'utf8');
/** Le contenu d'une balise, qui doit y être une seule fois. */
const meta = (html, name) => {
  const found = [...html.matchAll(/<meta (?:name|property)="([^"]+)" content="([^"]*)">/g)].filter(([, key]) => key === name);
  assert.equal(found.length, 1, name);
  return found[0][2];
};

test('une page par pierre du catalogue, et rien d’autre', () => {
  assert.equal(made.status, 0, made.stderr);
  assert.deepEqual(readdirSync(join(folder, 'pierre')).sort(), stones.map(({ id }) => `${id}.html`).sort());
});

test('l’aperçu montre le nom et la photo de la pierre, avec son auteur et sa licence', () => {
  for (const stone of stones) {
    const html = page(stone.id);
    const [{ author, license }] = stone.pictures;
    assert.ok(meta(html, 'og:title').startsWith(stone.title), stone.id);
    assert.ok(meta(html, 'og:title').length <= 60, stone.id);
    const description = meta(html, 'og:description');
    assert.ok(description.includes(author) && description.includes(license), stone.id);
    // Plus long, une messagerie pourrait couper le crédit
    assert.ok(description.length <= 125, stone.id);
    assert.equal(meta(html, 'og:image'), site + hashed(stone));
    assert.equal(meta(html, 'og:url'), `${site}pierre/${stone.id}.html`);
    // Au-delà d'environ 300 Ko, WhatsApp peut ne pas la montrer
    assert.ok(readFileSync(`../${stone.pictures[0].file}`).length < 300_000, stone.id);
  }
});

test('les dimensions annoncées sont celles de la photo', () => {
  // Lues par ailleurs avec ffprobe
  for (const [id, width, height] of [['turquoise', 429, 513], ['diamond', 440, 458], ['sunstone', 254, 190]]) {
    assert.equal(meta(page(id), 'og:image:width'), `${width}`);
    assert.equal(meta(page(id), 'og:image:height'), `${height}`);
  }
});

test('la page ouvre la fiche, sans balise « refresh » qu’une messagerie suivrait', () => {
  for (const { id } of stones) {
    assert.ok(page(id).includes(`location.replace('../#/stones/${id}')`), id);
    assert.doesNotMatch(page(id), /http-equiv/i);
  }
});

test('sans JavaScript, la page donne le crédit avec ses liens', () => {
  const agate = page('agate').split('<noscript>')[1];
  assert.ok(agate.includes(stones.find(({ id }) => id === 'agate').pictures[0].url));
  assert.ok(agate.includes('href="https://creativecommons.org/licenses/by/2.0/deed.fr">CC BY 2.0</a>'));
  assert.ok(page('howlite').includes('</a>, domaine public</p>'));
});

const invented = (picture) => ({
  id: 'exemple', title: 'L\'"œil" <b>', overview: 'Noir & blanc',
  pictures: [{ author: 'A & B <x@y>', license: 'CC0', url: 'https://exemple.test/?a=1&b="2"', ...picture }],
});
const options = { site, image: { path: 'a.jpg', width: 1, height: 1 }, licenses: { CC0: 'https://exemple.test/cc0' } };

test('les signes du HTML dans un nom ou un auteur restent du texte', () => {
  const html = pageOf(invented(), options);
  assert.equal(meta(html, 'og:description'), 'Noir &amp; blanc. Photo : A &amp; B &lt;x@y&gt;, CC0.');
  assert.doesNotMatch(html, /<b>|<x@y>|b="2"/);
});

test('une licence sans lien, une photo absente ou une adresse incomplète arrêtent tout', () => {
  assert.throws(() => pageOf(invented({ license: 'Inconnue' }), options), /licence sans lien/);
  for (const [name, args, message] of [
    ['sans photo', [build('sans-photo', 'ruby'), site], /ruby : sa photo/],
    ['sans adresse', [folder], /<https:/],
    ['sans « / » final', [folder, 'https://pierres.example'], /incomplète/],
  ]) {
    const { status, stderr } = run(...args);
    assert.notEqual(status, 0, name);
    assert.match(stderr, message, name);
  }
  assert.throws(() => readdirSync(join(root, 'sans-photo/pierre')), 'aucune page à moitié faite');
});
