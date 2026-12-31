// Garde l'appli sur l'appareil pour l'ouvrir sans réseau. Demande un site compilé avec `--web-content-hash` : la liste des
// fichiers (precache_manifest.json) et leurs noms, qui changent avec leur contenu, viennent de là. Sans elle, rien n'est gardé.
// Le moteur de dessin n'est gardé que s'il vient de Google, comme en ligne (donc pas avec `--no-web-resources-cdn`).
//
// Dès la première visite : l'appli, ses textes, et les photos vues. Dès la deuxième : les autres vignettes, quelques-unes par
// jour de visite, sauf en économie de données. Toutes d'un coup (5,3 Mo) coûteraient à l'hébergeur quatre premières visites.
// Les miniatures (petites cartes) ne se gardent que vues : une vignette déjà là les remplace, sans rien télécharger.
'use strict';

const PAGES = 'edelsten-pages';
const FILES = 'edelsten-fichiers';
const OUTSIDE = 'edelsten-ailleurs';

const MANIFEST = 'precache_manifest.json';
const BOOTSTRAP = 'flutter_bootstrap.js';

/** Ceux qui gardent leur nom d'une version à l'autre, avec la page elle-même. */
const FIXED = [BOOTSTRAP, 'logo.png'];

/** La petite page d'une pierre (tool/pages.mjs), adresse des liens partagés. */
const stonePage = /^pierre\/([a-z-]+)\.html$/;

/** Les vignettes jamais vues gardées par jour de visite, environ 30 ko chacune, et où est noté le dernier jour servi. */
const THUMBNAILS_A_DAY = 15;
const LAST_DAY = 'dernier-jour-de-vignettes';

/** Un réseau qui ne répond pas ne doit pas retarder longtemps une appli déjà gardée. */
const PATIENCE = 4000;

const root = self.registration.scope;
const address = (path) => new URL(path, root).href;

/**
 * Rangés avec les autres fichiers dès qu'on les voit, pas d'office : lourds, inutiles pour lire, ou que la version en ligne ne
 * demande jamais (la communauté d'exemple, la liste des fichiers au format des téléphones, le web lisant celle en `.json`, et le
 * logo de l'appli, le web montrant `logo.png`).
 */
const onDemand = /^assets\/(NOTICES|AssetManifest\.[0-9a-f]{8}\.bin$)|\/data\/sample_|\/images\//;
const thumbnails = /\/images\/thumbnails\//;
const miniatures = /\/images\/miniatures\//;

/**
 * Ce que l'appli charge d'ailleurs : son moteur de dessin, ses polices et le code de Firebase, à des adresses qui portent leur
 * version. Une version nouvelle remplace l'ancienne. Jamais ce que dit la communauté : gardé, il passerait pour à jour.
 */
const versioned = /^https:\/\/www\.gstatic\.com\/(flutter-canvaskit|firebasejs)\/([^/]+)\//;
const isOutside = (url) => versioned.test(url) || url.startsWith('https://fonts.gstatic.com/');

/** `main.dart.0123abcd.js`, `NOTICES.0123abcd` : une autre version aurait un autre nom. */
const isHashed = (url) => url.startsWith(root) && /\.[0-9a-f]{8}(\.\w+){0,2}$/.test(url);

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET') return;
  const url = request.url.split(/[?#]/)[0];
  if (request.mode === 'navigate') {
    if (url === root || url === address('index.html')) event.respondWith(fresh(event, root));
    // Elle ne sert qu'aux messageries : ici, la fiche tout de suite, même sans réseau
    const [, stone] = url.startsWith(root) ? (stonePage.exec(url.slice(root.length)) ?? []) : [];
    if (stone) event.respondWith(Response.redirect(address(`#/stones/${stone}`)));
  } else if (FIXED.map(address).includes(url)) {
    event.respondWith(fresh(event, url));
  } else if (isOutside(request.url)) {
    event.respondWith(kept(event, OUTSIDE, request.url));
  } else if (isHashed(url) && miniatures.test(url)) {
    event.respondWith(miniature(event, url));
  } else if (isHashed(url) && thumbnails.test(url)) {
    event.respondWith(thumbnail(event, url));
  } else if (isHashed(url)) {
    event.respondWith(kept(event, FILES, url));
  }
});

/** La version du site ; celle qui est gardée si le réseau manque, tarde, ou si l'hébergeur a coupé le site. */
async function fresh(event, url) {
  const saved = await (await caches.open(PAGES)).match(url);
  const response = fetch(event.request);
  if (!saved) return response;
  const late = new Promise((resolve) => setTimeout(resolve, PATIENCE));
  const first = await Promise.race([response, late]).catch(() => undefined);
  return first?.ok ? first : saved;
}

/** Un fichier dont l'adresse change avec le contenu : gardé, il est toujours bon. */
async function kept(event, name, url) {
  const cache = await caches.open(name);
  const saved = await cache.match(url);
  if (saved) return saved;
  const response = await fetch(event.request);
  // Le script d'un autre site arrive parfois sans dire s'il est bon (`opaque`) : `visit` le reprendra.
  if (response.ok) event.waitUntil(cache.put(url, response.clone()).catch(() => {}));
  return response;
}

/** La miniature gardée, sinon la vignette de la même photo si elle l'est : la même image, en plus grand. */
async function miniature(event, url) {
  const cache = await caches.open(FILES);
  return (await cache.match(url)) ?? (await otherSize(cache, url)) ?? kept(event, FILES, url);
}

/** La vignette ; si elle ne peut pas venir, la miniature gardée, moins nette mais mieux que rien. */
async function thumbnail(event, url) {
  const response = await kept(event, FILES, url).catch(() => undefined);
  if (response?.ok) return response;
  return (await otherSize(await caches.open(FILES), url)) ?? response ?? Response.error();
}

/** La vignette gardée d'une miniature, ou l'inverse. Dans la même version du site : la photo a pu changer depuis. */
async function otherSize(cache, url) {
  const manifest = await (await caches.open(PAGES)).match(address(MANIFEST));
  const current = manifest ? paths(await manifest.json()) : [];
  if (!current.includes(url.slice(root.length))) return undefined;
  const start = url.slice(root.length).replace(/[0-9a-f]{8}\.webp$/, '')
    .replace(/(thumbnails|miniatures)/, (size) => (size === 'miniatures' ? 'thumbnails' : 'miniatures'));
  const other = current.find((path) => path.startsWith(start));
  return other && cache.match(address(other));
}

// La page dit à chaque ouverture ce qu'elle a chargé : à la première, ce fichier n'était pas encore là pour le voir.
let work = Promise.resolve();
self.addEventListener('message', (event) => {
  if (event.data?.type !== 'visite') return;
  // Une à la fois : deux onglets se marcheraient dessus. Une panne n'enlève rien, la visite suivante reprend.
  work = work.then(() => visit(event.data)).catch(() => {});
  event.waitUntil(work);
});

async function visit({ loaded, frugal }) {
  const pages = await caches.open(PAGES);
  const files = await caches.open(FILES);
  const before = await pages.match(address(MANIFEST));
  const known = before ? paths(await before.json()) : [];

  const manifest = await download(address(MANIFEST), { cache: 'no-cache' });
  const current = paths(await manifest.clone().json());
  const main = current.find((path) => /^main\.dart\.[0-9a-f]{8}\.js$/.test(path));
  if (!main) return;

  const shipped = current.map(address).filter(isHashed);
  // Une miniature que sa vignette a remplacée est dite chargée, sans l'avoir été
  const replaced = new Set();
  for (const url of loaded.filter((one) => miniatures.test(one))) if (await otherSize(files, url)) replaced.add(url);
  await addMissing(files, shipped.filter((url) => !onDemand.test(url.slice(root.length)) || (loaded.includes(url) && !replaced.has(url))));
  await addMissing(await caches.open(OUTSIDE), loaded.filter(isOutside));

  // En dernier, et ensemble : sans réseau, la page ne demande que des fichiers déjà là.
  const urls = [root, ...FIXED.map(address)];
  const fixed = await Promise.all(urls.map((url) => download(url, { cache: 'no-cache' })));
  // Une nouvelle version vient d'être publiée : la liste lue n'est pas la sienne.
  if (!(await fixed[1].clone().text()).includes(main)) return;
  await Promise.all(urls.map((url, i) => pages.put(url, fixed[i])));
  await pages.put(address(MANIFEST), manifest);

  // La version d'avant reste : un onglet ouvert peut encore s'en servir.
  await forget(files, new Set([...shipped, ...known.map(address)]));
  await forgetOldVersions(loaded);

  if (known.length && !frugal) await addThumbnailsOfTheDay(pages, files, shipped.filter((url) => thumbnails.test(url)));
}

/** La suite des vignettes, une fois par jour : ouvrir l'appli dix fois ne coûte pas dix fois plus. */
async function addThumbnailsOfTheDay(pages, files, urls) {
  const today = String(Math.floor(Date.now() / 86_400_000));
  const last = await pages.match(address(LAST_DAY));
  if (last && (await last.text()) === today) return;
  const kept = new Set((await files.keys()).map(({ url }) => url));
  const missing = urls.filter((url) => !kept.has(url)).slice(0, THUMBNAILS_A_DAY);
  if (!missing.length) return;
  // Noté avant : une visite interrompue ne recommence pas une part entière à la suivante
  await pages.put(address(LAST_DAY), new Response(today));
  await addMissing(files, missing);
}

const paths = (manifest) => manifest.entries.map(({ url }) => url);

async function download(url, options) {
  const response = await fetch(url, { credentials: 'omit', ...options });
  if (!response.ok) throw new Error(`${response.status} ${url}`);
  return response;
}

/** Quelques-uns à la fois, pour laisser passer ce que la page demande. */
async function addMissing(cache, urls) {
  const waiting = [...new Set(urls)];
  const next = async () => {
    for (let url = waiting.shift(); url; url = waiting.shift()) {
      if (!(await cache.match(url))) await cache.put(url, await download(url));
    }
  };
  await Promise.all([next(), next(), next(), next()]);
}

async function forget(cache, wanted) {
  for (const { url } of await cache.keys()) if (!wanted.has(url)) await cache.delete(url);
}

async function forgetOldVersions(loaded) {
  const versions = new Map(loaded.map((url) => versioned.exec(url)).filter(Boolean).map(([, name, version]) => [name, version]));
  const cache = await caches.open(OUTSIDE);
  for (const { url } of await cache.keys()) {
    const [, name, version] = versioned.exec(url) ?? [];
    if (versions.has(name) && versions.get(name) !== version) await cache.delete(url);
  }
}
