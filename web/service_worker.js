// Garde l'appli sur l'appareil pour l'ouvrir sans réseau. Demande un site compilé avec `--web-content-hash` : la liste des
// fichiers (precache_manifest.json) et leurs noms, qui changent avec leur contenu, viennent de là. Sans elle, rien n'est gardé.
// Le moteur de dessin n'est gardé que s'il vient de Google, comme en ligne (donc pas avec `--no-web-resources-cdn`).
//
// Dès la première visite : l'appli, ses textes, et les photos vues. Dès la deuxième : la miniature (petites cartes, 5 ko) des
// pierres jamais vues, une part par jour de visite, sauf en économie de données. Sans réseau, elle remplace la vignette (liste,
// 30 ko), qui ne se garde que vue, comme la photo : toutes les vignettes d'avance coûtaient 5,3 Mo par personne à l'hébergeur.
// Une vignette déjà là remplace de même sa miniature, sans rien télécharger.
'use strict';

const PAGES = 'edelsten-pages';
const FILES = 'edelsten-fichiers';
const OUTSIDE = 'edelsten-ailleurs';

const MANIFEST = 'precache_manifest.json';

/** Ceux qui gardent leur nom d'une version à l'autre, avec la page elle-même. */
const FIXED = ['logo.png'];

/** La petite page d'une pierre (tool/pages.mjs), adresse des liens partagés. */
const stonePage = /^pierre\/([a-z-]+)\.html$/;

/** Les miniatures jamais vues gardées par jour de visite, environ 5 ko chacune, et où est noté le dernier jour servi. */
const MINIATURES_A_DAY = 75;
const LAST_DAY = 'dernier-jour-de-miniatures';

/** Un réseau qui ne répond pas ne doit pas retarder longtemps une appli déjà gardée. */
const PATIENCE = 4000;

/** Redemandée pendant qu'elle arrive, une vignette n'est pas téléchargée deux fois, sauf si la première demande dure trop. */
const GIVE_UP = 20_000;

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
const pictures = /\/images\//;

/**
 * Le code de l'appli, publié deux fois (`--wasm`) : en JavaScript, ou en WebAssembly (`.wasm`, et le `.mjs` qui le lance), plus rapide,
 * que Flutter choisit dans Chromium. Un navigateur n'en lit qu'un : seul celui-là est gardé.
 */
const code = /^main\.dart\.[0-9a-f]{8}\.(js|mjs|wasm)$/;
const isWasm = (path) => /\.(mjs|wasm)$/.test(path);

/**
 * Ce que l'appli charge d'ailleurs : son moteur de dessin, ses polices et le code de Firebase, à des adresses qui portent leur
 * version. Une version nouvelle remplace l'ancienne. Jamais ce que dit la communauté : gardé, il passerait pour à jour.
 */
const versioned = /^https:\/\/www\.gstatic\.com\/(flutter-canvaskit|firebasejs)\/([^/]+)\//;
/** Dans la page : la version du moteur de dessin que son code demande. */
const engineOfPage = /"engineRevision":\s*"([0-9a-f]+)"/;
const isOutside = (url) => versioned.test(url) || url.startsWith('https://fonts.gstatic.com/');

/** `main.dart.0123abcd.wasm`, `NOTICES.0123abcd` : une autre version aurait un autre nom. */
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
  if (response.status === 404 && replaceable.test(url)) return (await inCurrentVersion(cache, url)) ?? response;
  // Le script d'un autre site arrive parfois sans dire s'il est bon (`opaque`) : `visit` le reprendra.
  if (response.ok) {
    const keeping = cache.put(url, response.clone()).then(() => pictures.test(url) && tell(event, 'image-gardee', url));
    event.waitUntil(keeping.catch(() => {}));
  }
  return response;
}

/** Ce qu'une page d'avant peut montrer dans sa version d'après : les images et les licences, jamais du code ni des données. */
const replaceable = /\/images\/|\/NOTICES\./;

/** La liste des fichiers en ligne, redemandée une fois par minute au plus : plusieurs images manquent souvent ensemble. */
let online;
function onlineFiles() {
  if (!online) {
    const asked = download(address(MANIFEST), { cache: 'no-cache' }).then(async (manifest) => paths(await manifest.json()));
    online = asked;
    const forget = () => online === asked && (online = undefined);
    asked.catch(forget);
    setTimeout(forget, 60_000);
  }
  return online;
}

/**
 * Une version vient d'être publiée, et l'hébergeur n'a plus les fichiers changés de celle qu'un onglet ouvert affiche : le même sous
 * son nouveau nom, et gardé sous ce nom. Undefined s'il n'existe plus.
 */
async function inCurrentVersion(cache, url) {
  const nameless = (path) => path.replace(/\.[0-9a-f]{8}(?=(\.\w+)?$)/, '');
  try {
    const wanted = nameless(url.slice(root.length));
    const path = (await onlineFiles()).find((one) => isHashed(address(one)) && nameless(one) === wanted);
    if (!path) return undefined;
    await addMissing(cache, [address(path)]);
    return await cache.match(address(path));
  } catch {
    return undefined;
  }
}

/**
 * À la page qui a demandé cette image (lib/core/services/browser_pictures.dart) : remplacée, elle la redemandera ; gardée, le
 * réseau marche, c'est le moment. Jamais dit avant que l'image soit gardée : redemandée, elle doit être là.
 */
async function tell(event, type, url) {
  (await self.clients.get(event.clientId))?.postMessage({ type, url });
}

/** La miniature gardée, sinon la vignette de la même photo si elle l'est : la même image, en plus grand. */
async function miniature(event, url) {
  const cache = await caches.open(FILES);
  return (await cache.match(url)) ?? (await otherSize(cache, url)) ?? kept(event, FILES, url);
}

const coming = new Map();

/** Une vignette prise au réseau, ou celle qui en arrive déjà ; undefined s'il ne la donne pas. */
async function fetchThumbnail(event, url) {
  let response = coming.get(url);
  if (!response) {
    response = kept(event, FILES, url).catch(() => undefined);
    coming.set(url, response);
    const done = () => coming.get(url) === response && coming.delete(url);
    response.then(done);
    setTimeout(done, GIVE_UP);
  }
  // Une copie : la même réponse ne se lit qu'une fois
  return (await response)?.clone();
}

/** La vignette ; si elle ne vient pas, ou tarde, la miniature gardée : moins nette, mais la pierre se reconnaît. */
async function thumbnail(event, url) {
  const cache = await caches.open(FILES);
  const saved = await cache.match(url);
  if (saved) return saved;
  const small = await otherSize(cache, url);
  const response = fetchThumbnail(event, url);
  if (!small) return (await response) ?? Response.error();
  // Arrivée trop tard pour cette fois, la vignette est quand même gardée pour la suivante
  event.waitUntil(response);
  const late = new Promise((resolve) => setTimeout(resolve, PATIENCE));
  const first = await Promise.race([response, late]);
  if (first?.ok) return first;
  event.waitUntil(tell(event, 'image-remplacee', url));
  return small;
}

/** La vignette gardée d'une miniature, ou l'inverse. Dans la même version du site : la photo a pu changer depuis. */
async function otherSize(cache, url) {
  const manifest = await (await caches.open(PAGES)).match(address(MANIFEST));
  const current = manifest ? paths(await manifest.json()) : [];
  const path = url.slice(root.length);
  const other = current.includes(path) && twin(current, path);
  return other ? cache.match(address(other)) : undefined;
}

/** Dans la liste des fichiers du site, la vignette de la même photo qu'une miniature, ou l'inverse. */
function twin(current, path) {
  const start = path.replace(/[0-9a-f]{8}\.webp$/, '')
    .replace(/(thumbnails|miniatures)/, (size) => (size === 'miniatures' ? 'thumbnails' : 'miniatures'));
  return current.find((other) => other.startsWith(start));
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
  // Comme la page ouverte, qui dit ce qu'elle a chargé
  const wasm = loaded.some((url) => url.startsWith(root) && code.test(url.slice(root.length)) && isWasm(url));
  const codes = current.filter((path) => code.test(path));
  const main = codes.filter((path) => isWasm(path) === (wasm && codes.some(isWasm)));
  if (!main.length) return;

  const shipped = current.filter((path) => !code.test(path) || main.includes(path)).map(address).filter(isHashed);
  // Une miniature que sa vignette a remplacée est dite chargée, sans l'avoir été
  const replaced = new Set();
  for (const url of loaded.filter((one) => miniatures.test(one))) if (await otherSize(files, url)) replaced.add(url);
  await addMissing(files, shipped.filter((url) => !onDemand.test(url.slice(root.length)) || (loaded.includes(url) && !replaced.has(url))));
  // En dernier, et ensemble : sans réseau, la page ne demande que des fichiers déjà là.
  const urls = [root, ...FIXED.map(address)];
  const fixed = await Promise.all(urls.map((url) => download(url, { cache: 'no-cache' })));
  // La page dit quel code elle charge. Une nouvelle version vient d'être publiée : la liste lue n'est pas la sienne.
  const page = await fixed[0].clone().text();
  if (!main.every((path) => page.includes(path))) return;
  // Celle qui parle peut être la page d'avant, avec un autre moteur : sans le sien, la nouvelle ne s'ouvrirait pas hors connexion.
  const [, engine] = engineOfPage.exec(page) ?? [];
  const needed = loaded.filter(isOutside).map((url) => (engine ? url.replace(/(\/flutter-canvaskit\/)[^/]+/, `$1${engine}`) : url));
  await addMissing(await caches.open(OUTSIDE), needed);
  await Promise.all(urls.map((url, i) => pages.put(url, fixed[i])));
  await pages.put(address(MANIFEST), manifest);

  // La version d'avant reste : un onglet ouvert peut encore s'en servir. Pas l'autre code de celle-ci, que ce navigateur ne lit plus.
  await forget(files, new Set([...shipped, ...known.filter((path) => !codes.includes(path)).map(address)]));
  await forgetOldVersions(needed);

  if (known.length && !frugal) await addMiniaturesOfTheDay(pages, files, current);
}

/** La suite des miniatures, une fois par jour : ouvrir l'appli dix fois ne coûte pas dix fois plus. */
async function addMiniaturesOfTheDay(pages, files, current) {
  const today = String(Math.floor(Date.now() / 86_400_000));
  const last = await pages.match(address(LAST_DAY));
  if (last && (await last.text()) === today) return;
  const kept = new Set((await files.keys()).map(({ url }) => url));
  const has = (path) => !!path && kept.has(address(path));
  // Une pierre dont la vignette est gardée a déjà son image, en mieux
  const missing = current.filter((path) => miniatures.test(path) && isHashed(address(path)))
    .filter((path) => !has(path) && !has(twin(current, path)))
    .slice(0, MINIATURES_A_DAY).map(address);
  if (!missing.length) return;
  // Noté avant : une visite interrompue ne recommence pas une part entière à la suivante
  await pages.put(address(LAST_DAY), new Response(today));
  await addMissing(files, missing);
}

const paths = (manifest) => manifest.entries.map(({ url }) => url);

/** Sans `credentials: 'omit'` : Firefox et Safari ne retrouveraient pas dans leur cache ce que la page vient de charger, et le rechargeraient. */
async function download(url, options) {
  const response = await fetch(url, options);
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

/** Un seul moteur de dessin aussi : celui du JavaScript et celui du WebAssembly ont la même version, pas le même nom. */
async function forgetOldVersions(loaded) {
  const versions = new Map(loaded.map((url) => versioned.exec(url)).filter(Boolean).map(([, name, version]) => [name, version]));
  const cache = await caches.open(OUTSIDE);
  for (const { url } of await cache.keys()) {
    const [, name, version] = versioned.exec(url) ?? [];
    const unused = name === 'flutter-canvaskit' && !loaded.includes(url);
    if (versions.has(name) && (versions.get(name) !== version || unused)) await cache.delete(url);
  }
}
