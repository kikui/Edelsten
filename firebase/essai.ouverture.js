// Combien de temps attend une personne qui ouvre Edelsten pour la première fois sur un téléphone modeste : processeur ralenti 4 fois
// et 4G lente, simulés dans Chromium. Sur le site compilé dans public/ (npm run essai-ouverture), servi compressé.
// `PASSAGES=5` : plus de mesures, pour comparer deux versions (`DOSSIER`, dans hebergeur.js). `PROFIL=fichier.cpuprofile` : où part
// le calcul, à ouvrir dans Chrome, sur une version compilée avec `--profile` pour lire les noms. `DETAIL=1` : chaque fichier, quand il est demandé et reçu.
import assert from 'node:assert/strict';
import { readdirSync, writeFileSync } from 'node:fs';
import { after, before, test } from 'node:test';
import { file, folder, hosting, talkAbout } from './hebergeur.js';
import { launch, Person } from './navigateur.js';

/** « Slow 4G » des outils de Chrome : 1,6 Mbit/s et 150 ms, avec la correction qu'ils y mettent, chaque demande attendant une fois. */
const slow4G = { offline: false, latency: 150 * 3.75, downloadThroughput: (1.6e6 / 8) * 0.9, uploadThroughput: (750e3 / 8) * 0.9 };
const slowdown = 4;

/** Au-delà, chercher ce qui a ralenti (`DETAIL=1`) : un cinquième de plus que mesuré le 01/01/2027 (WebAssembly), une machine occupée en prenant sa part. */
const most = { splash: 2, home: 22, trends: 24, list: 3 };

const passes = Number(process.env.PASSAGES || 3);

const host = await hosting();
let browser;
before(async () => {
  // Compressés d'avance : la première visite attendrait sinon la compression, que l'hébergeur a déjà faite
  for (const path of readdirSync(folder, { recursive: true })) if (/\.(m?js|wasm|json|html|otf)$/.test(path)) file(path);
  await talkAbout(['amethyst', 'quartz', 'ruby', 'emerald', 'agate']);
  browser = await launch();
});
after(async () => {
  await browser?.close();
  host.close();
});

/** Une première visite, dans un navigateur vide : les secondes depuis l'adresse ouverte. */
async function firstVisit(context) {
  const phone = await browser.newContext({
    viewport: { width: 390, height: 760 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true, locale: 'fr-FR',
    // Ce qu'il demande échapperait au réseau lent, et la liste paraîtrait instantanée ; il ne télécharge presque rien de plus
    // que la page (essai.poids.js)
    serviceWorkers: 'block',
  });
  phone.setDefaultTimeout(120_000);
  const visitor = new Person('Le visiteur', await phone.newPage());
  const { page } = visitor;
  try {
    const tools = await phone.newCDPSession(page);
    await tools.send('Network.enable');
    await tools.send('Network.emulateNetworkConditions', slow4G);
    await tools.send('Emulation.setCPUThrottlingRate', { rate: slowdown });
    await page.addInitScript(() => {
      window.addEventListener('flutter-first-frame', () => performance.mark('accueil'), { once: true });
    });

    if (process.env.PROFIL) {
      await tools.send('Profiler.enable');
      await tools.send('Profiler.start');
    }
    const files = new Map();
    let start;
    tools.on('Network.requestWillBeSent', ({ requestId, request, timestamp }) => {
      start ??= timestamp;
      files.set(requestId, { url: request.url, asked: timestamp - start });
    });
    tools.on('Network.loadingFinished', ({ requestId, timestamp, encodedDataLength }) => {
      const one = files.get(requestId);
      if (one) Object.assign(one, { got: timestamp - start, size: encodedDataLength });
    });

    await page.goto(`${host.site}/`, { waitUntil: 'commit' });
    await visitor.text('Ouvrir le grimoire').waitFor();
    await visitor.text(/7 personnes sur 9/).waitFor();
    const trends = await page.evaluate(() => performance.now() / 1000);
    const { splash, home } = await page.evaluate(() => ({
      splash: performance.getEntriesByName('first-contentful-paint')[0].startTime / 1000,
      home: performance.getEntriesByName('accueil')[0].startTime / 1000,
    }));
    const before = Date.now();
    await visitor.button('Ouvrir le grimoire').click();
    await visitor.text(/Agate/).waitFor();
    const list = (Date.now() - before) / 1000;
    if (process.env.PROFIL) writeFileSync(process.env.PROFIL, JSON.stringify((await tools.send('Profiler.stop')).profile));
    if (process.env.DETAIL) {
      for (const { url, asked, got, size } of files.values()) {
        context.diagnostic(`${asked.toFixed(1)} → ${got?.toFixed(1) ?? '…'} s, ${Math.round((size ?? 0) / 1000)} ko ${url.slice(0, 120)}`);
      }
    }
    assert.deepEqual(visitor.errors, []);
    return { splash, home, trends, list };
  } catch (error) {
    context.diagnostic(await visitor.report());
    throw error;
  } finally {
    await phone.close();
  }
}

const middle = (values) => [...values].sort((a, b) => a - b)[Math.floor(values.length / 2)];

test(`première ouverture sur un téléphone modeste, ${passes} fois`, async (context) => {
  const all = [];
  for (let i = 0; i < passes; i++) all.push(await firstVisit(context));
  const names = { splash: 'logo', home: 'accueil lisible', trends: 'tendances', list: 'de l’accueil à la liste' };
  for (const [key, name] of Object.entries(names)) {
    const values = all.map((one) => one[key]);
    context.diagnostic(`${name} : ${middle(values).toFixed(1)} s (${values.map((value) => value.toFixed(1)).join(', ')})`);
  }
  for (const [key, name] of Object.entries(names)) {
    const value = middle(all.map((one) => one[key]));
    assert.ok(value <= most[key], `${name} : ${value.toFixed(1)} s, ${most[key]} au plus`);
  }
});
