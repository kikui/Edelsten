// L'appli s'ouvre-t-elle encore réseau coupé, après une première visite ? Dans Chromium, sur le site compilé dans public/ et
// l'émulateur d'hébergement. Lancé par tool/publier.sh (npm run essai-hors-ligne), avec n'importe quelle configuration : le
// relais ne laisse passer que le site et Google (moteur de dessin, polices, code de Firebase), jamais le vrai projet.
import assert from 'node:assert/strict';
import http from 'node:http';
import net from 'node:net';
import { after, before, test } from 'node:test';
import { engine, launch, Person, site } from './navigateur.js';

const outside = ['www.gstatic.com', 'fonts.gstatic.com'];
/** Le manifeste (nom et icône de l'appli installée), que WebKit redemande à chaque page, ne sert pas à l'ouvrir. */
const needed = (url) => (url.startsWith(site) && url !== `${site}/manifest.json`) || outside.includes(new URL(url).hostname);
/** Une photo ou une vignette jamais vue n'est pas gardée, ni toutes les miniatures dès le premier jour : c'est voulu. */
const picture = /\/images\/(stones|thumbnails|miniatures)\//;

/**
 * Tout le réseau du navigateur, service worker compris. Coupé, il ne répond plus à rien : `setOffline` seul ne dirait que ce que
 * Playwright sait couper.
 */
async function network() {
  const sockets = new Set();
  const state = { cut: false };
  const keep = (socket) => {
    sockets.add(socket);
    socket.on('close', () => sockets.delete(socket)).on('error', () => socket.destroy());
  };
  const server = http.createServer((request, response) => {
    if (state.cut || !request.url.startsWith(`${site}/`)) return request.socket.destroy();
    const forward = http.request(request.url, { method: request.method, headers: request.headers, agent: false }, (answer) => {
      response.writeHead(answer.statusCode, answer.headers);
      answer.pipe(response);
    });
    forward.on('error', () => response.destroy());
    request.pipe(forward);
  });
  server.on('connection', keep);
  server.on('connect', ({ url }, socket, head) => {
    const [host, port] = url.split(':');
    if (state.cut || port !== '443' || !outside.includes(host)) return socket.destroy();
    const far = net.connect(443, host, () => {
      socket.write('HTTP/1.1 200 OK\r\n\r\n');
      far.write(head);
      far.pipe(socket).pipe(far);
    });
    keep(far);
    socket.on('close', () => far.destroy());
    far.on('close', () => socket.destroy());
  });
  await new Promise((ready) => server.listen(0, '127.0.0.1', ready));
  const drop = () => sockets.forEach((socket) => socket.destroy());
  return {
    address: `http://127.0.0.1:${server.address().port}`,
    cut: () => {
      state.cut = true;
      drop();
    },
    close: () => {
      drop();
      server.close();
    },
  };
}

let relay;
let browser;
let context;
let visitor;
let failed = false;
const arrive = async () => (visitor = new Person('Le visiteur', await context.newPage()));

before(async () => {
  relay = await network();
  browser = await launch({ proxy: { server: relay.address } });
  context = await browser.newContext({ viewport: { width: 400, height: 1400 }, locale: 'fr-FR' });
  context.setDefaultTimeout(30_000);
  await arrive();
});
after(async () => {
  await browser?.close();
  relay?.close();
});

/** Une étape part de la précédente : rien après un échec, qui montre ce que le visiteur a sous les yeux. */
const step = (name, run) => test(name, async (t) => {
  if (failed) return t.skip('une étape d’avant a échoué');
  try {
    await run();
    assert.deepEqual(visitor.errors, [], 'erreurs dans le navigateur');
  } catch (error) {
    failed = true;
    t.diagnostic(await visitor.report());
    throw error;
  }
});

step('première visite : l’appli se garde sur l’appareil', async () => {
  await visitor.open('/', 'Ouvrir le grimoire');
  // La liste des fichiers est rangée en dernier, une fois tout le reste gardé
  const kept = () => visitor.page.evaluate(async () => !!(await caches.match('precache_manifest.json')));
  for (const end = Date.now() + 60_000; !(await kept()); await visitor.page.waitForTimeout(500)) {
    assert.ok(Date.now() < end, 'une minute après l’ouverture, le service worker n’a toujours pas tout gardé');
  }
});

/**
 * Les vignettes du site auxquelles le service worker répond, et leur nombre. Demandées comme le fait l'appli : avec
 * `cache: 'no-store'`, Firefox hors connexion refuse sans même passer par le service worker.
 */
const thumbnails = () => visitor.page.evaluate(async () => {
  const manifest = await (await caches.match('precache_manifest.json')).json();
  const all = manifest.entries.map(({ url }) => url).filter((url) => url.includes('/images/thumbnails/'));
  const answers = await Promise.all(all.map((url) => fetch(url).then(({ ok }) => ok, () => false)));
  return { all: all.length, answered: answers.filter(Boolean).length };
});

/** Autant que `MINIATURES_A_DAY` dans web/service_worker.js. */
const miniaturesADay = 60;
step('deuxième visite : une part des miniatures jamais vues', async () => {
  await visitor.open('/', 'Ouvrir le grimoire');
  const kept = () => visitor.page.evaluate(async () => {
    const files = await caches.open('edelsten-fichiers');
    return (await files.keys()).filter(({ url }) => url.includes('/images/miniatures/')).length;
  });
  for (const end = Date.now() + 60_000; (await kept()) < miniaturesADay; await visitor.page.waitForTimeout(500)) {
    assert.ok(Date.now() < end, `une minute après le retour, ${await kept()} miniatures gardées sur ${miniaturesADay}`);
  }
});

const missing = [];
step('le réseau est coupé', async () => {
  // Sinon le cache ordinaire du navigateur, qu'il vide quand il veut, cacherait un oubli du service worker
  // (les autres moteurs n'ont pas de commande pour le vider)
  if (engine === 'chromium') await (await context.newCDPSession(visitor.page)).send('Network.clearBrowserCache');
  relay.cut();
  await context.setOffline(true);
  // Le service worker ne garde pas ce fichier pour la page : s'il arrive, l'essai ne prouverait rien
  const answer = await visitor.page.evaluate(() => fetch('manifest.json', { cache: 'no-store' }).then(() => 'reçu', () => 'coupé'));
  assert.equal(answer, 'coupé');

  await visitor.page.close();
  await arrive();
  visitor.page.on('requestfailed', (request) => {
    if (needed(request.url()) && !picture.test(request.url())) missing.push(request.url());
  });
});

// Avant les autres : au retour du réseau, une fiche ouverte chargerait Firebase, que l'étape d'après couperait
step('réseau coupé : le lien partagé d’une pierre', async () => {
  await visitor.page.goto('about:blank');
  await visitor.page.goto(`${site}/pierre/ruby.html`);
  await visitor.page.waitForURL(/\/#\/stones\/ruby$/);
  await visitor.text('Rubis').waitFor();
  await visitor.page.waitForTimeout(1000);
  assert.deepEqual(missing, [], 'demandés au réseau, donc pas gardés');
});

for (const [name, path, ready, look = async () => {}] of [
  ['l’accueil', '/', 'Ouvrir le grimoire'],
  ['la liste des pierres', '/stones', /Agate/],
  ['une fiche', '/stones/quartz', 'Quartz', async () => {
    await visitor.tab('Résumé');
    await visitor.text(/SiO2/).waitFor();
  }],
  ['les notes', '/notes', /Aucune note pour l’instant/],
]) {
  step(`réseau coupé : ${name}`, async () => {
    await visitor.open(path, ready);
    await look();
    // Les polices peuvent arriver après la première image
    await visitor.page.waitForTimeout(1000);
    assert.deepEqual(missing, [], 'demandés au réseau, donc pas gardés');
  });
}

step('réseau coupé : une vignette jamais vue est remplacée par sa miniature', async () => {
  const { all, answered } = await thumbnails();
  assert.ok(answered >= miniaturesADay && answered < all, `${answered} vignettes sur ${all} ont une image`);
});

step('réseau mort, que le navigateur croit bon', async () => {
  // Un wifi sans Internet : l'appli tente de joindre la communauté, donc demande aussi le code de Firebase
  await context.setOffline(false);
  await visitor.open('/', 'Ouvrir le grimoire');
  await visitor.text(/Vérifie ta connexion/).waitFor();
  assert.deepEqual(missing, [], 'demandés au réseau, donc pas gardés');
});
