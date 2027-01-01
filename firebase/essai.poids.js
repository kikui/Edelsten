// Ce que chaque visite coûte à l'hébergeur, service worker compris, dans Chromium (`NAVIGATEUR` : un autre) : première ouverture, liste, puis les retours
// jusqu'à ce que toutes les pierres aient une image sans réseau.
// Sur le site compilé dans public/ (npm run essai-poids), servi compressé comme chez Firebase : son émulateur ne compresse rien.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import http from 'node:http';
import { tmpdir } from 'node:os';
import { after, before, test } from 'node:test';
import { brotliCompressSync, constants } from 'node:zlib';
import { database, launch, Person } from './navigateur.js';

/** Au-delà, l'offre gratuite (10 Go par mois) fait moins de 8 000 premières visites : chercher ce qui a grossi. */
const mostForFirstVisit = 1250;

/** Ce que coûte, chaque jour de visite, la part de miniatures jamais vues que garde le service worker. */
const mostForNextDay = 450;

/** Ce que coûtent tous ces jours ensemble, et leur nombre : au-delà, revoir la part (`MINIATURES_A_DAY`) ou le poids des miniatures. */
const mostForEveryDay = 1200;
const mostDays = 4;

const types = {
  html: 'text/html; charset=utf-8', js: 'text/javascript', json: 'application/json', webp: 'image/webp', png: 'image/png',
  jpg: 'image/jpeg', otf: 'font/otf', ttf: 'font/ttf',
};
const packed = new Map();

/** Un fichier du site, compressé une seule fois ; les images le sont déjà. */
function file(path) {
  if (!packed.has(path)) {
    const content = readFileSync(`public/${path}`);
    const small = !/\.(webp|png|jpg)$/.test(path);
    packed.set(path, {
      small,
      etag: `"${createHash('sha1').update(content).digest('hex')}"`,
      body: small ? brotliCompressSync(content, { params: { [constants.BROTLI_PARAM_QUALITY]: 9 } }) : content,
    });
  }
  return packed.get(path);
}

/** Ce que l'hébergeur a envoyé depuis le dernier relevé : adresse et octets. */
let sent = [];
/** L'hébergeur ne répond plus : comme sans réseau, service worker compris. */
let down = false;
const server = http.createServer((request, response) => {
  if (down) return request.socket.destroy();
  const path = decodeURIComponent(new URL(request.url, 'http://site').pathname).slice(1) || 'index.html';
  if (path.includes('..') || !existsSync(`public/${path}`)) return response.writeHead(404).end();
  const { small, etag, body } = file(path);
  const headers = {
    etag,
    'content-type': types[path.split('.').at(-1)] ?? 'application/octet-stream',
    // Comme dans firebase.json
    'cache-control': path.startsWith('assets/') ? 'public, max-age=31536000, immutable' : 'no-cache',
    ...(small && { 'content-encoding': 'br' }),
  };
  if (request.headers['if-none-match'] === etag) return response.writeHead(304, headers).end();
  sent.push({ path, size: body.length });
  response.writeHead(200, headers).end(body);
});

const kind = (path) => (/\/images\//.test(path) ? 'photos' : /\.js$/.test(path) ? 'code' : 'reste');
const kilo = (files) => Math.round(files.reduce((all, { size }) => all + size, 0) / 1000);

/** Relève ce qui est parti pendant [action], et l'écrit. */
async function weigh(context, action) {
  sent = [];
  await action();
  const parts = ['code', 'photos', 'reste'].map((name) => `${name} ${kilo(sent.filter(({ path }) => kind(path) === name))}`);
  context.diagnostic(`${kilo(sent)} ko chez l’hébergeur (${parts.join(', ')}), ${sent.length} fichiers`);
  const largest = [...sent].sort((a, b) => b.size - a.size).slice(0, 6);
  context.diagnostic(`les plus lourds : ${largest.map((one) => `${one.path} ${kilo([one])}`).join(', ')}`);
  return { total: kilo(sent), files: sent };
}

const titles = new Map(JSON.parse(readFileSync('../assets/data/stones.json', 'utf8')).map(({ id, title }) => [id, title]));

let site;
const profiles = [];
before(async () => {
  await new Promise((ready) => server.listen(0, '127.0.0.1', ready));
  site = `http://127.0.0.1:${server.address().port}`;
});
after(() => {
  for (const profile of profiles) rmSync(profile, { recursive: true, force: true });
  server.closeAllConnections();
  server.close();
});

/** Une communauté qui a déjà parlé : l'accueil montre alors ces cinq pierres et leurs photos. */
async function talkAbout(ids) {
  const count = (value) => ({ integerValue: String(value) });
  const stones = Object.fromEntries(ids.map((stone) => [stone, {
    mapValue: { fields: { people: count(9), words: { mapValue: { fields: { calme: count(7) } } } } },
  }]));
  await database('/trends/all', { method: 'PATCH', body: { fields: { stones: { mapValue: { fields: stones } } } } });
}

/** Dans une fenêtre ordinaire, comme tout le monde : en navigation privée, WebKit téléchargerait tout deux fois, faute de cache. */
const arrive = async (viewport) => {
  const profile = mkdtempSync(`${tmpdir()}/edelsten-poids-`);
  profiles.push(profile);
  const context = await launch({ viewport, locale: 'fr-FR' }, profile);
  context.setDefaultTimeout(30_000);
  return new Person('Le visiteur', await context.newPage());
};

/** Attend que plus rien ne parte pendant 3 s : le service worker télécharge après la page. */
async function quiet(page) {
  for (let last = -1; last !== sent.length;) {
    last = sent.length;
    await page.waitForTimeout(3000);
  }
}

async function openHome(visitor) {
  await visitor.page.goto(`${site}/`);
  await visitor.text('Ouvrir le grimoire').waitFor({ timeout: 60_000 });
  await visitor.text(/7 personnes sur 9/).waitFor();
  // La liste des fichiers est gardée en dernier par le service worker
  for (let left = 60; left && !(await visitor.page.evaluate(async () => !!(await caches.match('precache_manifest.json')))); left--) {
    await visitor.page.waitForTimeout(500);
  }
  await quiet(visitor.page);
}

for (const [name, viewport] of [['un téléphone', { width: 390, height: 760 }], ['un ordinateur', { width: 1366, height: 768 }]]) {
  test(`première ouverture sur ${name}, puis la liste et une deuxième visite`, async (context) => {
    const usual = ['amethyst', 'quartz', 'ruby', 'emerald', 'agate'];
    await talkAbout(usual);
    const visitor = await arrive(viewport);
    const { page } = visitor;
    const step = (title, run) => context.test(title, run);
    try {
      await step('première ouverture', async (t) => {
        const { total, files } = await weigh(t, () => openHome(visitor));
        assert.ok(total <= mostForFirstVisit, `${total} ko à la première ouverture, ${mostForFirstVisit} au plus`);
        const paths = files.map(({ path }) => path);
        const large = /images\/(stones|thumbnails)\//;
        assert.deepEqual(paths.filter((path) => large.test(path)), [], 'plus grand qu’une miniature dès l’accueil');
        assert.ok(paths.some((path) => /images\/miniatures\//.test(path)), 'aucune photo sur l’accueil');
        // Par contenu : le même fichier sous deux adresses coûte aussi deux fois
        const contents = paths.map((path) => file(path).etag);
        assert.deepEqual(paths.filter((_, i) => contents.indexOf(contents[i]) !== i && !/shaders/.test(paths[i])), [], 'envoyé deux fois');
        const useless = /\/data\/sample_|AssetManifest\.[0-9a-f]{8}\.bin$|NOTICES/;
        assert.deepEqual(paths.filter((path) => useless.test(path)), [], 'envoyé sans que la version en ligne le lise');
      });
      let list;
      await step('ouvrir la liste', async (t) => {
        list = await weigh(t, async () => {
          await visitor.button('Ouvrir le grimoire').click();
          await visitor.text(/Agate/).waitFor();
          await quiet(page);
        });
      });
      const comeBack = (t) => weigh(t, async () => {
        await page.goto('about:blank');
        await openHome(visitor);
      });
      /** Le service worker croit que la dernière part date d'un autre jour. */
      const nextDay = () => page.evaluate(async () => {
        const pages = await caches.open('edelsten-pages');
        const day = (await pages.keys()).find(({ url }) => url.endsWith('/dernier-jour-de-miniatures'));
        await pages.put(day, new Response('0'));
      });
      const only = (size, { files }) => files.filter(({ path }) => path.includes(`images/${size}/`)).map(({ path }) => path);
      const stone = (path) => path.split('/').at(-1).split('.')[0];
      const seen = only('thumbnails', list).map(stone);
      const days = [];
      await step('deuxième visite : une part des miniatures, aucune vignette', async (t) => {
        const back = await comeBack(t);
        days.push(back);
        const part = only('miniatures', back);
        assert.ok(part.length > 0, 'aucune miniature gardée');
        assert.deepEqual(back.files.filter(({ path }) => /images\/(stones|thumbnails)\//.test(path)), [], 'plus grand qu’une miniature');
        assert.deepEqual(part.filter((path) => seen.includes(stone(path))), [], 'miniature envoyée alors que la vignette est gardée');
        assert.ok(back.total <= mostForNextDay, `${back.total} ko à la deuxième visite, ${mostForNextDay} au plus`);
      });
      await step('troisième visite le même jour : plus rien', async (t) => {
        const { total } = await comeBack(t);
        assert.ok(total <= 20, `${total} ko à la troisième visite`);
      });
      await step('une pierre de plus sur l’accueil, sa vignette déjà gardée : pas de miniature', async (t) => {
        const id = seen.find((one) => !usual.includes(one));
        await talkAbout([...usual.slice(1), id]);
        const { files } = await comeBack(t);
        await visitor.text(titles.get(id)).waitFor();
        assert.deepEqual(files.filter(({ path }) => /images\//.test(path)), []);
      });
      await step('les jours suivants : le reste des miniatures, puis plus rien', async (t) => {
        for (let last = days[0]; only('miniatures', last).length; days.push(last)) {
          assert.ok(days.length <= mostDays, `plus de ${mostDays} jours pour tout garder`);
          await nextDay();
          last = await comeBack(t);
          assert.ok(last.total <= mostForNextDay, `${last.total} ko un jour de retour, ${mostForNextDay} au plus`);
        }
        days.pop();
        const sent = days.flatMap((day) => only('miniatures', day));
        assert.equal(new Set(sent).size, sent.length, 'une miniature envoyée deux fois');
        // Sur l'accueil à la première ouverture, ou leur vignette vue dans la liste : les autres pierres ont déjà une image
        assert.ok(sent.length >= titles.size - 40 && sent.length < titles.size, `${sent.length} miniatures pour ${titles.size} pierres`);
        const total = days.reduce((all, day) => all + day.total, 0);
        t.diagnostic(`${days.length} jours de retour et ${total} ko pour avoir une image de chaque pierre sans réseau`);
        assert.ok(total <= mostForEveryDay, `${total} ko en tout, ${mostForEveryDay} au plus`);
      });
      await step('sans réseau : chaque pierre a une image dans la liste', async () => {
        down = true;
        try {
          const missing = await page.evaluate(async () => {
            const manifest = await (await caches.match('precache_manifest.json')).json();
            const all = manifest.entries.map(({ url }) => url).filter((url) => url.includes('/images/thumbnails/'));
            const answers = await Promise.all(all.map((url) => fetch(url).then(({ ok }) => ok, () => false)));
            return all.filter((_, i) => !answers[i]);
          });
          assert.deepEqual(missing, []);
        } finally {
          down = false;
        }
      });
      assert.deepEqual(visitor.errors, []);
    } catch (error) {
      context.diagnostic(await visitor.report());
      throw error;
    } finally {
      await page.context().close();
    }
  });
}
