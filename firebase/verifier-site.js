// Le site compilé dans public/, servi par l'émulateur d'hébergement avec les réglages de firebase.json.
// Lancé par tool/publier.sh (npm run verifier-site) ; PROJET : l'identifiant attendu dans l'appli compilée ; SITE : l'adresse à
// vérifier à la place de l'émulateur, une fois en ligne.
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import { test } from 'node:test';

const { hosting } = JSON.parse(readFileSync('firebase.json', 'utf8')).emulators;
const site = process.env.SITE ?? `http://127.0.0.1:${hosting.port}`;
const get = (path) => fetch(site + path);
// Sans le contenu : en ligne, chaque octet compte dans l'offre gratuite
const head = (path) => fetch(site + path, { method: 'HEAD' });
const cache = (response) => response.headers.get('cache-control');

const stones = JSON.parse(readFileSync('../assets/data/stones.json', 'utf8'));
// Les noms publiés, qui changent avec le contenu ; `hors-ligne.test.js` contrôle ce que web/service_worker.js en fait
const published = JSON.parse(readFileSync('public/precache_manifest.json', 'utf8')).entries.map(({ url }) => `/${url}`);
const assets = published.filter((path) => path.startsWith('/assets/'));
const publishedAs = (start, end) => published.find((path) => path.startsWith(`${start}.`) && path.endsWith(end));

test("l'accueil est la page de l'appli", async () => {
  const response = await get('/');
  assert.equal(response.status, 200);
  // Le code que lance la page est bien celui qui est publié avec elle
  const page = await response.text();
  for (const type of ['js', 'mjs', 'wasm']) {
    const main = publishedAs('/main.dart', `.${type}`);
    assert.ok(main && page.includes(main.slice(1)), `la page ne lance pas le code publié (.${type})`);
  }
});

test('le code en WebAssembly est servi sous son vrai type', async () => {
  // Sinon le navigateur le refuse, et l'appli ne s'ouvre pas
  const type = async (end) => (await head(publishedAs('/main.dart', end))).headers.get('content-type');
  assert.equal(await type('.wasm'), 'application/wasm');
  assert.match(await type('.mjs'), /^(text|application)\/javascript/);
});

test('ce qui garde son nom est redemandé à chaque visite', async () => {
  // Gardés par le navigateur, ils cacheraient la nouvelle version.
  const paths = ['/', ...published.filter((path) => !assets.includes(path)), '/precache_manifest.json', '/service_worker.js'];
  for (const path of ['/index.html', '/logo.png']) assert.ok(paths.includes(path), path);
  for (const path of paths) {
    const response = await head(path);
    assert.equal(response.status, 200, path);
    assert.equal(cache(response), 'no-cache', path);
  }
});

test('photos, textes et polices, dont le nom change avec le contenu, sont gardés sans être redemandés', async () => {
  for (const { id } of stones) {
    assert.ok(publishedAs(`/assets/assets/images/stones/${id}`, '.jpg'), id);
    assert.ok(publishedAs(`/assets/assets/images/thumbnails/${id}`, '.webp'), id);
    assert.ok(publishedAs(`/assets/assets/images/miniatures/${id}`, '.webp'), id);
  }
  assert.ok(publishedAs('/assets/assets/data/stones', '.json'));
  for (const path of assets) {
    assert.match(path, /\.[0-9a-f]{8}(\.\w+)?$/);
    const response = await head(path);
    assert.equal(response.status, 200, path);
    assert.equal(cache(response), 'public, max-age=31536000, immutable', path);
  }
});

test('le navigateur ne devine pas le type des fichiers', async () => {
  for (const path of ['/', publishedAs('/main.dart', '.js'), assets[0]]) {
    assert.equal((await head(path)).headers.get('x-content-type-options'), 'nosniff', path);
  }
});

test("l'aperçu d'un lien partagé montre une image, à son adresse complète", async () => {
  const page = await (await get('/')).text();
  // Une messagerie lit la page sans lancer l'appli, et n'accepte pas d'adresse relative
  const image = /<meta property="og:image" content="([^"]*)">/.exec(page)?.[1];
  assert.equal(image, `https://${process.env.PROJET}.web.app/partage.jpg`);
  const response = await head(new URL(image).pathname);
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('content-type'), 'image/jpeg');
});

test("l'aperçu du lien d'une pierre montre sa photo, et la page est redemandée à chaque fois", async () => {
  for (const { id, title } of stones) {
    const response = await get(`/pierre/${id}.html`);
    assert.equal(response.status, 200, id);
    assert.equal(cache(response), 'no-cache', id);
    const page = await response.text();
    assert.ok(page.includes(`<meta property="og:title" content="${title} : `), id);
    const image = /<meta property="og:image" content="([^"]*)">/.exec(page)?.[1];
    assert.equal(image, `https://${process.env.PROJET}.web.app${publishedAs(`/assets/assets/images/stones/${id}`, '.jpg')}`);
  }
});

test("une adresse inconnue n'ouvre pas l'appli", async () => {
  assert.equal((await get('/inconnue')).status, 404);
});

test("l'appli compilée vise le bon projet, sans copie du moteur de dessin", () => {
  assert.ok(process.env.PROJET, 'PROJET manque');
  assert.ok(readFileSync(`public${publishedAs('/main.dart', '.js')}`, 'utf8').includes(`"${process.env.PROJET}"`));
  assert.ok(!existsSync('public/canvaskit'));
});
