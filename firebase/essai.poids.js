// Ce que chaque visite coûte à l'hébergeur, service worker compris, dans Chromium (`NAVIGATEUR` : un autre) : première ouverture, liste, puis les retours
// jusqu'à ce que toutes les pierres aient une image sans réseau.
// Sur le site compilé dans public/ (npm run essai-poids), servi compressé comme chez Firebase : son émulateur ne compresse rien.
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { after, test } from 'node:test';
import { file, hosting, talkAbout } from './hebergeur.js';
import { engine, launch, Person } from './navigateur.js';

/** Au-delà, l'offre gratuite (10 Go par mois) fait moins de 8 000 premières visites : chercher ce qui a grossi. */
const mostForFirstVisit = 1250;

/** Ce que coûte, chaque jour de visite, la part de miniatures jamais vues que garde le service worker. */
const mostForNextDay = 450;

/** Ce que coûtent tous ces jours ensemble, et leur nombre : au-delà, revoir la part (`MINIATURES_A_DAY`) ou le poids des miniatures. */
const mostForEveryDay = 1200;
const mostDays = 4;

/** Ce que l'hébergeur a envoyé depuis le dernier relevé : adresse et octets. */
let sent = [];
const host = await hosting((one) => sent.push(one));

const kind = (path) => (/\/images\//.test(path) ? 'photos' : /\.(js|mjs|wasm)$/.test(path) ? 'code' : 'reste');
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

const { site } = host;
const profiles = [];
after(() => {
  for (const profile of profiles) rmSync(profile, { recursive: true, force: true });
  host.close();
});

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
        // Publié deux fois, en WebAssembly et en JavaScript : ce navigateur n'en lit qu'un
        const codes = paths.filter((path) => path.startsWith('main.dart.')).map((path) => path.split('.').at(-1)).sort();
        assert.deepEqual(codes, engine === 'chromium' ? ['mjs', 'wasm'] : ['js']);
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
        const shown = [...usual.slice(1), id];
        await talkAbout(shown);
        const { files } = await comeBack(t);
        await visitor.text(titles.get(id)).waitFor();
        // Les nouvelles pierres, plus bas, prennent parfois les leurs : construites si les tendances tardent, qui les repoussent ensuite
        const wrong = ({ path }) => /images\/(stones|thumbnails)\//.test(path) || (/images\//.test(path) && shown.includes(stone(path)));
        assert.deepEqual(files.filter(wrong), []);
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
        host.cut(true);
        try {
          const missing = await page.evaluate(async () => {
            const manifest = await (await caches.match('precache_manifest.json')).json();
            const all = manifest.entries.map(({ url }) => url).filter((url) => url.includes('/images/thumbnails/'));
            const answers = await Promise.all(all.map((url) => fetch(url).then(({ ok }) => ok, () => false)));
            return all.filter((_, i) => !answers[i]);
          });
          assert.deepEqual(missing, []);
        } finally {
          host.cut(false);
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
