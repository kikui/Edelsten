// Le site compilé dans public/, servi par l'émulateur d'hébergement avec les réglages de firebase.json.
// Lancé par tool/publier.sh (npm run verifier-site) ; PROJET : l'identifiant attendu dans l'appli compilée ; SITE : l'adresse à
// vérifier à la place de l'émulateur, une fois en ligne.
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { test } from 'node:test';

const { hosting } = JSON.parse(readFileSync('firebase.json', 'utf8')).emulators;
const site = process.env.SITE ?? `http://127.0.0.1:${hosting.port}`;
const get = (path) => fetch(site + path);
// Sans le contenu : en ligne, chaque octet compte dans l'offre gratuite
const head = (path) => fetch(site + path, { method: 'HEAD' });
const cache = (response) => response.headers.get('cache-control');

const photos = '/assets/assets/images';
const stones = JSON.parse(readFileSync('../assets/data/stones.json', 'utf8'));

test("l'accueil est la page de l'appli", async () => {
  const response = await get('/');
  assert.equal(response.status, 200);
  assert.match(await response.text(), /flutter_bootstrap\.js/);
});

test('tout ce qui change à chaque version est redemandé à chaque visite', async () => {
  // Les noms de ces fichiers ne changent jamais : gardés, ils mêleraient deux versions de l'appli.
  const paths = [
    '/',
    '/index.html',
    '/manifest.json',
    ...readdirSync('public').filter((name) => /\.(js|json)$/.test(name)).map((name) => `/${name}`),
    ...readdirSync('public/assets', { withFileTypes: true })
      .filter((file) => file.isFile() && !file.name.startsWith('.'))
      .map((file) => `/assets/${file.name}`),
    '/assets/assets/data/stones.json',
    '/assets/fonts/MaterialIcons-Regular.otf',
  ];
  assert.ok(paths.includes('/main.dart.js'));
  for (const path of paths) {
    const response = await head(path);
    assert.equal(response.status, 200, path);
    assert.equal(cache(response), 'no-cache', path);
  }
});

test('photos et vignettes sont gardées une semaine', async () => {
  for (const { id } of stones) {
    for (const path of [`${photos}/stones/${id}.jpg`, `${photos}/thumbnails/${id}.webp`]) {
      const response = await head(path);
      assert.equal(response.status, 200, path);
      assert.equal(cache(response), 'public, max-age=604800', path);
    }
  }
});

test('le navigateur ne devine pas le type des fichiers', async () => {
  for (const path of ['/', '/main.dart.js', `${photos}/thumbnails/${stones[0].id}.webp`]) {
    assert.equal((await head(path)).headers.get('x-content-type-options'), 'nosniff', path);
  }
});

test("une adresse inconnue n'ouvre pas l'appli", async () => {
  assert.equal((await get('/inconnue')).status, 404);
});

test("l'appli compilée vise le bon projet, sans copie du moteur de dessin", () => {
  assert.ok(process.env.PROJET, 'PROJET manque');
  assert.ok(readFileSync('public/main.dart.js', 'utf8').includes(`"${process.env.PROJET}"`));
  assert.ok(!existsSync('public/canvaskit'));
});
