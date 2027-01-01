// web/service_worker.js, avec un faux réseau et de faux caches : ce qui est gardé, quand, et ce que la page reçoit sans réseau.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import vm from 'node:vm';

const site = 'https://pierres.example/';
const engine = (version) => `https://www.gstatic.com/flutter-canvaskit/${version}/canvaskit.wasm`;
const font = 'https://fonts.gstatic.com/s/roboto/v1/r.woff2';
const data = 'assets/assets/data/stones.11111111.json';
const photo = 'assets/assets/images/stones/ruby.22222222.jpg';
const thumbnail = 'assets/assets/images/thumbnails/ruby.33333333.webp';
const miniature = 'assets/assets/images/miniatures/ruby.99999999.webp';
const notices = 'assets/NOTICES.44444444';
const mainOf = (hash) => `main.dart.${hash}.js`;

/** Un site publié : adresse → contenu. */
function version(hash, assets = [data, photo, thumbnail, miniature, notices]) {
  const paths = ['index.html', 'logo.png', 'icons/Icon-512.png', mainOf(hash), ...assets];
  return {
    [site]: `page ${mainOf(hash)}`,
    ...Object.fromEntries(paths.map((path) => [site + path, `${path} ${hash}`])),
    [`${site}precache_manifest.json`]: JSON.stringify({ version: 1, entries: paths.map((url) => ({ url })) }),
  };
}

function browser(published) {
  const stores = new Map();
  const listeners = {};
  const state = { site: { ...published, [engine('v1')]: 'moteur', [font]: 'police' }, network: 'ok', asked: [], options: [], told: [], day: 20_000 };
  const urlOf = (request) => (typeof request === 'string' ? request : request.url);
  const open = async (name) => {
    if (!stores.has(name)) stores.set(name, new Map());
    const store = stores.get(name);
    return {
      match: async (request) => store.get(urlOf(request))?.clone(),
      put: async (request, response) => void store.set(urlOf(request), response),
      delete: async (request) => store.delete(urlOf(request)),
      keys: async () => [...store.keys()].map((url) => ({ url })),
    };
  };
  const fetch = async (request, options = {}) => {
    const url = urlOf(request);
    state.asked.push(url);
    state.options.push(options);
    if (state.network === 'absent') throw new TypeError('Failed to fetch');
    if (state.network === 'muet') return new Promise(() => {});
    // Plus long que la patience du service worker (ici 4 ms), moins que ce qu'il laisse à une demande (ici 200 ms)
    if (state.network === 'lent') await new Promise((resolve) => setTimeout(resolve, 30));
    if (state.network === 'coupé') return new Response('quota', { status: 429 });
    const body = state.site[url.split('?')[0]];
    return body === undefined ? new Response('', { status: 404 }) : new Response(body);
  };
  const self = {
    registration: { scope: site },
    clients: {
      claim: async () => {},
      get: async (id) => (id === 'page' ? { postMessage: ({ type, url }) => state.told.push([type, url]) } : undefined),
    },
    skipWaiting: async () => {},
    addEventListener: (type, listener) => (listeners[type] = listener),
  };
  // Les minuteries passent vite : seul leur ordre compte.
  const context = { self, caches: { open }, fetch, URL, Response, Promise, Date: { now: () => state.day * 86_400_000 }, setTimeout: (action, delay) => setTimeout(action, delay > 10_000 ? 200 : 4) };
  vm.runInNewContext(readFileSync('../web/service_worker.js', 'utf8'), context);

  return Object.assign(state, {
    kept: () => [...stores.values()].flatMap((store) => [...store.keys()]),
    async visit({ loaded = [engine('v1'), font], frugal = false } = {}) {
      state.asked = [];
      let done;
      listeners.message({ data: { type: 'visite', loaded, frugal }, waitUntil: (work) => (done = work) });
      await done;
    },
    /** Ce que la page reçoit ; undefined si le service worker laisse faire le navigateur. */
    async get(url, { mode = 'cors', method = 'GET' } = {}) {
      state.asked = [];
      state.told = [];
      let answer;
      const waiting = [];
      listeners.fetch({
        clientId: 'page',
        request: { url, mode, method },
        respondWith: (response) => (answer = response),
        waitUntil: (work) => waiting.push(work),
      });
      const response = await answer;
      // Un réseau muet ne finit jamais ce qu'il a commencé
      await Promise.race([Promise.all(waiting), new Promise((resolve) => setTimeout(resolve, 60))]);
      return response && { status: response.status, to: response.headers.get('location'), text: await response.text() };
    },
  });
}

const open = (state) => state.get(`${site}?de=partage`, { mode: 'navigate' });

test('après une visite, tout ce qu’il faut pour ouvrir et lire est là sans réseau', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit();
  state.network = 'absent';
  assert.equal((await open(state)).text, `page ${mainOf('aaaaaaaa')}`);
  for (const url of [...['logo.png', mainOf('aaaaaaaa'), data].map((path) => site + path), engine('v1'), font]) {
    assert.equal((await state.get(url)).status, 200, url);
  }
});

test('il demande les fichiers comme la page, pour que Firefox et Safari les reprennent dans leur cache', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit();
  assert.ok(state.options.length);
  assert.deepEqual(state.options.filter((options) => 'credentials' in options), []);
});

test('le lien partagé d’une pierre ouvre sa fiche sans rien demander au réseau', async () => {
  const state = browser(version('aaaaaaaa'));
  const follow = (path) => state.get(site + path, { mode: 'navigate' });
  assert.equal((await follow('pierre/tiger-eye.html?de=message')).to, `${site}#/stones/tiger-eye`);
  assert.deepEqual(state.asked, []);
  // Le reste va au site, qui dit si la page existe
  for (const path of ['pierre/', 'pierre/ruby', 'autre/pierre/ruby.html', 'pierre/a/ruby.html']) assert.equal(await follow(path), undefined);
  assert.equal(await state.get(`${site}pierre/ruby.html`), undefined, 'lue par une page, pas ouverte');
});

test('la première visite ne télécharge ni photo, ni licences, ni icône', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit();
  assert.deepEqual(state.asked.filter((url) => /images|NOTICES|icons/.test(url)), []);
});

test('ce que la version en ligne ne lit jamais n’est gardé que si la page l’a demandé', async () => {
  const sample = 'assets/assets/data/sample_feelings.55555555.json';
  const forPhones = 'assets/AssetManifest.66666666.bin';
  const forWeb = 'assets/AssetManifest.bin.77777777.json';
  const logo = 'assets/assets/images/logo.88888888.png';
  const state = browser(version('aaaaaaaa', [data, sample, forPhones, forWeb, logo]));
  await state.visit();
  assert.deepEqual(state.kept().filter((url) => /sample_|AssetManifest|logo\./.test(url)).sort(), [site + forWeb, `${site}logo.png`]);
  // Compilée sans Firebase, l'appli lit la communauté d'exemple : elle s'ouvre alors aussi sans réseau
  await state.visit({ loaded: [site + sample] });
  assert.ok(state.kept().includes(site + sample));
});

test('une photo vue avant ou après est gardée, une autre non', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit({ loaded: [site + photo] });
  await state.get(site + notices);
  state.network = 'absent';
  assert.equal((await state.get(site + photo)).status, 200);
  assert.equal((await state.get(site + notices)).status, 200);
  // Ni l'une ni l'autre taille : une panne de réseau, comme sans service worker
  for (const path of [thumbnail, miniature]) assert.notEqual((await state.get(site + path).catch(() => undefined))?.status, 200);
});

test('une vignette gardée remplace la miniature, sans rien télécharger', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit({ loaded: [site + thumbnail] });
  assert.equal((await state.get(site + miniature)).text, `${thumbnail} aaaaaaaa`);
  assert.deepEqual(state.asked, []);
  // Le navigateur la dit pourtant chargée
  await state.visit({ loaded: [site + miniature] });
  assert.ok(!state.asked.includes(site + miniature));
  assert.ok(!state.kept().includes(site + miniature));
});

test('une photo changée ne se montre pas par sa vignette d’avant', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit({ loaded: [site + thumbnail] });
  const changed = miniature.replace('99999999', 'abcdabcd');
  state.site[site + changed] = 'nouvelle photo';
  assert.equal((await state.get(site + changed)).text, 'nouvelle photo');
});

test('une miniature vue est gardée, et remplace sa vignette tant que le réseau manque', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit({ loaded: [site + miniature] });
  assert.ok(state.kept().includes(site + miniature));
  for (const network of ['absent', 'coupé']) {
    state.network = network;
    assert.equal((await state.get(site + miniature)).text, `${miniature} aaaaaaaa`);
    assert.equal((await state.get(site + thumbnail)).text, `${miniature} aaaaaaaa`);
  }
  state.network = 'ok';
  assert.equal((await state.get(site + thumbnail)).text, `${thumbnail} aaaaaaaa`);
});

test('un réseau qui tarde ou se tait : la miniature gardée tout de suite, la vignette pour la fois suivante', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit({ loaded: [site + miniature] });
  state.network = 'muet';
  assert.equal((await state.get(site + thumbnail)).text, `${miniature} aaaaaaaa`);
  // La demande restée sans réponse ne sert plus à rien : une autre peut partir
  await new Promise((resolve) => setTimeout(resolve, 200));
  state.network = 'lent';
  assert.equal((await state.get(site + thumbnail)).text, `${miniature} aaaaaaaa`);
  assert.ok(state.kept().includes(site + thumbnail), 'arrivée trop tard, mais gardée');
  state.network = 'absent';
  assert.equal((await state.get(site + thumbnail)).text, `${thumbnail} aaaaaaaa`);
  // Sans miniature à montrer, on attend la vignette
  state.network = 'lent';
  const other = thumbnail.replace('ruby', 'opal');
  state.site[site + other] = 'opale';
  assert.equal((await state.get(site + other)).text, 'opale');
});

test('la page apprend ce qui est remplacé, puis ce qui est gardé, et pas avant', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit({ loaded: [site + miniature] });
  for (const network of ['absent', 'coupé', 'muet']) {
    state.network = network;
    await state.get(site + thumbnail);
    assert.deepEqual(state.told, [['image-remplacee', site + thumbnail]], network);
  }
});

test('une vignette en retard : remplacée, puis gardée', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit({ loaded: [site + miniature] });
  state.network = 'lent';
  await state.get(site + thumbnail);
  assert.deepEqual(state.told, [['image-remplacee', site + thumbnail], ['image-gardee', site + thumbnail]]);
  // Redemandée, elle est là, et il n'y a plus rien à dire : la page ne redemande pas sans fin
  assert.equal((await state.get(site + thumbnail)).text, `${thumbnail} aaaaaaaa`);
  assert.deepEqual(state.told, []);
});

test('une photo arrivée le dit aussi, un autre fichier non', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.get(site + photo);
  assert.deepEqual(state.told, [['image-gardee', site + photo]]);
  await state.get(site + data);
  assert.deepEqual(state.told, []);
});

test('une vignette redemandée pendant qu’elle arrive n’est pas téléchargée deux fois', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit({ loaded: [site + miniature] });
  state.network = 'lent';
  const first = state.get(site + thumbnail);
  await new Promise((resolve) => setTimeout(resolve, 12));
  const before = state.asked.length;
  assert.equal(before, 1);
  await state.get(site + thumbnail);
  assert.deepEqual(state.asked, [], 'demandée au réseau une seconde fois');
  await first;
  // Une demande perdue avec le réseau d'avant n'empêche pas d'en refaire une
  const other = browser(version('aaaaaaaa'));
  await other.visit({ loaded: [site + miniature] });
  other.network = 'muet';
  await other.get(site + thumbnail);
  other.network = 'ok';
  await new Promise((resolve) => setTimeout(resolve, 200));
  assert.equal((await other.get(site + thumbnail)).text, `${thumbnail} aaaaaaaa`);
});

test('la deuxième visite garde la miniature des pierres jamais vues, pas leur vignette ni leur photo', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit();
  assert.ok(!state.kept().includes(site + miniature), 'dès la première visite');
  await state.visit({ frugal: true });
  assert.ok(!state.kept().includes(site + miniature), 'en économie de données');
  await state.visit();
  assert.ok(state.kept().includes(site + miniature));
  assert.deepEqual(state.kept().filter((url) => /thumbnails|stones\//.test(url)), []);
  // Sans réseau, la liste montre la pierre par sa miniature
  state.network = 'absent';
  assert.equal((await state.get(site + thumbnail)).text, `${miniature} aaaaaaaa`);
});

test('les miniatures jamais vues arrivent par parts, une par jour de visite', async () => {
  const name = (size, i) => `assets/assets/images/${size}/pierre-${i}.${String(i).padStart(7, '0')}${size === 'miniatures' ? 'a' : 'b'}.webp`;
  const small = Array.from({ length: 180 }, (_, i) => name('miniatures', i));
  const large = Array.from({ length: 180 }, (_, i) => name('thumbnails', i));
  const state = browser(version('aaaaaaaa', [data, ...small, ...large]));
  const count = () => state.kept().filter((url) => /images\/miniatures/.test(url)).length;
  // Une miniature vue sur l'accueil et deux vignettes vues dans la liste : en plus de la part du jour
  await state.visit({ loaded: [site + small[5], site + large[0], site + large[179]] });
  assert.equal(count(), 1);
  await state.visit();
  assert.equal(count(), 76);
  assert.ok(!state.kept().includes(site + small[0]), 'sa vignette est gardée : rien à télécharger');
  await state.visit();
  assert.equal(count(), 76, 'une seule part par jour');
  state.day += 1;
  await state.visit({ frugal: true });
  assert.equal(count(), 76);
  await state.visit();
  assert.equal(count(), 151, 'l’économie de données n’use pas la part du jour');
  state.day += 7;
  await state.visit();
  assert.equal(count(), 178);
  state.day += 1;
  await state.visit();
  assert.deepEqual(state.asked.filter((url) => /images/.test(url)), []);
  assert.equal(state.kept().filter((url) => /thumbnails/.test(url)).length, 2, 'aucune vignette d’avance');
  state.network = 'absent';
  for (const path of [...small, ...large]) assert.equal((await state.get(site + path)).status, 200, path);
});

test('une visite interrompue pendant les miniatures n’enlève rien, et la suite vient le lendemain', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit();
  const lost = state.site[site + miniature];
  delete state.site[site + miniature];
  await state.visit();
  state.site[site + miniature] = lost;
  state.day += 1;
  await state.visit();
  state.network = 'absent';
  assert.equal((await open(state)).text, `page ${mainOf('aaaaaaaa')}`);
  assert.equal((await state.get(site + miniature)).status, 200);
});

test('une photo changée : sa nouvelle miniature vient avec la part du jour, l’ancienne part ensuite', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit();
  await state.visit();
  const changed = miniature.replace('99999999', 'abcdabcd');
  Object.assign(state.site, version('bbbbbbbb', [data, photo, thumbnail, changed, notices]));
  state.day += 1;
  await state.visit();
  assert.ok(state.kept().includes(site + changed));
  state.day += 1;
  await state.visit();
  assert.ok(!state.kept().includes(site + miniature));
});

test('avec du réseau, la nouvelle version s’ouvre tout de suite', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit();
  Object.assign(state.site, version('bbbbbbbb'));
  assert.equal((await open(state)).text, `page ${mainOf('bbbbbbbb')}`);
});

test('une version nouvelle ne retélécharge que ce qui change, et l’avant-dernière part', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit();
  Object.assign(state.site, version('bbbbbbbb'), { [engine('v2')]: 'moteur 2' });
  await state.visit({ loaded: [engine('v2')] });
  assert.ok(!state.asked.includes(site + data));
  assert.ok(state.kept().includes(site + mainOf('aaaaaaaa')), 'un onglet ouvert peut s’en servir');
  assert.ok(!state.kept().includes(engine('v1')));
  assert.ok(state.kept().includes(engine('v2')));
  assert.ok(state.kept().includes(font));
  await state.visit({ loaded: [engine('v2')] });
  assert.ok(!state.kept().includes(site + mainOf('aaaaaaaa')));
});

test('une mise à jour interrompue laisse la version d’avant entière', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit();
  Object.assign(state.site, version('bbbbbbbb'));
  delete state.site[site + mainOf('bbbbbbbb')];
  await state.visit();
  state.network = 'absent';
  assert.equal((await open(state)).text, `page ${mainOf('aaaaaaaa')}`);
  assert.equal((await state.get(site + mainOf('aaaaaaaa'))).status, 200);
});

test('une version publiée pendant que l’ancienne page est ouverte est gardée avec son propre moteur', async () => {
  const withEngine = (hash, revision) => {
    const published = version(hash);
    published[site] += ` {"engineRevision":"${revision}","builds":[]}`;
    return { ...published, [engine(revision)]: `moteur ${revision}` };
  };
  const [before, after] = ['a'.repeat(40), 'b'.repeat(40)];
  const state = browser(withEngine('aaaaaaaa', before));
  await state.visit({ loaded: [engine(before), font] });
  Object.assign(state.site, withEngine('bbbbbbbb', after));
  // La page d'avant, montrée parce que le réseau tardait, ne connaît que son moteur
  const moteur = state.site[engine(after)];
  delete state.site[engine(after)];
  await state.visit({ loaded: [engine(before), font] });
  const offline = async () => {
    state.network = 'absent';
    const page = (await open(state)).text;
    state.network = 'ok';
    return page;
  };
  assert.match(await offline(), /aaaaaaaa/, 'sans son moteur, la nouvelle version ne remplace pas celle qui s’ouvre');
  assert.ok(state.kept().includes(engine(before)));
  state.site[engine(after)] = moteur;
  await state.visit({ loaded: [engine(before), font] });
  assert.match(await offline(), /bbbbbbbb/);
  assert.ok(state.kept().includes(engine(after)), 'sans lui, l’appli ne s’ouvre plus');
});

test('une photo ou les licences changées pendant que la page est ouverte : elle reçoit les nouvelles', async () => {
  const state = browser(version('aaaaaaaa'));
  await state.visit();
  const changed = [photo, thumbnail, miniature, notices].map((path) => path.replace(/\.[0-9a-f]{8}/, '.abcdabcd'));
  for (const path of [photo, thumbnail, miniature, notices]) delete state.site[site + path];
  Object.assign(state.site, version('bbbbbbbb', [data, ...changed]));
  for (const [i, path] of [photo, miniature, notices].entries()) {
    const now = [changed[0], changed[2], changed[3]][i];
    assert.equal((await state.get(site + path)).text, `${now} bbbbbbbb`);
    assert.ok(state.kept().includes(site + now), 'gardée sous son nom, pour la suite');
    assert.ok(!state.kept().includes(site + path), 'pas sous celui d’une autre');
  }
  assert.equal((await state.get(site + thumbnail)).text, `${changed[1]} bbbbbbbb`);
  // Retirée du catalogue, ou du code : rien à donner à la place
  assert.equal((await state.get(site + photo.replace('ruby', 'opal'))).status, 404);
  assert.equal((await state.get(site + mainOf('aaaaaaaa').replace('aaaaaaaa', 'cccccccc'))).status, 404);
});

/** Un site compilé avec `--wasm` : le même code deux fois, que la page cite tous. */
const codeOf = (hash) => [`main.dart.${hash}.mjs`, `main.dart.${hash}.wasm`];
function doubled(hash) {
  const published = version(hash, [data, photo, thumbnail, miniature, notices, ...codeOf(hash)]);
  published[site] += ` ${codeOf(hash).join(' ')}`;
  return { ...published, [skwasm('v1')]: 'moteur wasm' };
}
const skwasm = (revision) => `https://www.gstatic.com/flutter-canvaskit/${revision}/skwasm.wasm`;
const codeKept = (state) => state.kept().filter((url) => url.includes('main.dart.')).map((url) => url.slice(site.length)).sort();

test('le code en WebAssembly ou en JavaScript : seul celui que la page a chargé est gardé', async () => {
  const state = browser(doubled('aaaaaaaa'));
  await state.visit({ loaded: [...codeOf('aaaaaaaa').map((path) => site + path), skwasm('v1'), font] });
  assert.deepEqual(codeKept(state), codeOf('aaaaaaaa'));
  assert.ok(!state.asked.includes(site + mainOf('aaaaaaaa')), 'téléchargé pour rien');
  state.network = 'absent';
  for (const path of codeOf('aaaaaaaa')) assert.equal((await state.get(site + path)).status, 200);

  const other = browser(doubled('aaaaaaaa'));
  await other.visit({ loaded: [site + mainOf('aaaaaaaa'), engine('v1')] });
  assert.deepEqual(codeKept(other), [mainOf('aaaaaaaa')]);
  assert.deepEqual(other.asked.filter((url) => /\.(mjs|wasm)$/.test(url) && url.startsWith(site)), []);
});

test('un navigateur qui passe au WebAssembly : l’autre code et son moteur partent, une mise à jour garde le même', async () => {
  const state = browser(doubled('aaaaaaaa'));
  await state.visit({ loaded: [site + mainOf('aaaaaaaa'), engine('v1'), font] });
  const loaded = [...codeOf('aaaaaaaa').map((path) => site + path), skwasm('v1')];
  await state.visit({ loaded });
  assert.deepEqual(codeKept(state), codeOf('aaaaaaaa'));
  assert.ok(state.kept().includes(skwasm('v1')) && state.kept().includes(font));
  assert.ok(!state.kept().includes(engine('v1')));
  Object.assign(state.site, doubled('bbbbbbbb'));
  // L'onglet ouvert peut encore se servir de la version d'avant, jusqu'à la visite suivante
  await state.visit({ loaded });
  assert.deepEqual(codeKept(state), [...codeOf('aaaaaaaa'), ...codeOf('bbbbbbbb')]);
  await state.visit({ loaded });
  assert.deepEqual(codeKept(state), codeOf('bbbbbbbb'));
});

test('la version suivante n’est plus publiée qu’en JavaScript : c’est lui qui est gardé', async () => {
  const state = browser(doubled('aaaaaaaa'));
  const loaded = [...codeOf('aaaaaaaa').map((path) => site + path), skwasm('v1')];
  await state.visit({ loaded });
  Object.assign(state.site, version('bbbbbbbb'));
  await state.visit({ loaded });
  state.network = 'absent';
  assert.equal((await open(state)).text, `page ${mainOf('bbbbbbbb')}`);
  assert.equal((await state.get(site + mainOf('bbbbbbbb'))).status, 200);
});

test('une version publiée pendant la visite n’est pas mêlée à la liste d’avant', async () => {
  const state = browser(version('aaaaaaaa'));
  state.site[site] = `page ${mainOf('bbbbbbbb')}`;
  await state.visit();
  assert.ok(!state.kept().includes(site));
});

for (const network of ['muet', 'coupé']) {
  test(`réseau ${network} : la version gardée s’ouvre`, async () => {
    const state = browser(version('aaaaaaaa'));
    await state.visit();
    state.network = network;
    assert.equal((await open(state)).text, `page ${mainOf('aaaaaaaa')}`);
  });
}

test('compilé sans --web-content-hash, rien n’est gardé et tout passe', async () => {
  const published = version('aaaaaaaa');
  delete published[`${site}precache_manifest.json`];
  const state = browser(published);
  await state.visit();
  assert.deepEqual(state.kept(), []);
  assert.equal((await open(state)).text, `page ${mainOf('aaaaaaaa')}`);
});

test('la communauté, les photos de Commons et les écritures ne passent pas par là', async () => {
  const state = browser(version('aaaaaaaa'));
  for (const url of [
    'https://firestore.googleapis.com/v1/projects/p',
    'https://thumb.wikimedia.org/a.12345678.jpg',
    `${site}inconnue`,
  ]) {
    assert.equal(await state.get(url), undefined, url);
  }
  assert.equal(await state.get(site, { mode: 'navigate', method: 'POST' }), undefined);
  assert.equal(await state.get(`${site}inconnue`, { mode: 'navigate' }), undefined);
});
