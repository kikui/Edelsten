// Outils de l'essai dans un navigateur (essai.*.js) : des personnes, chacune avec son navigateur, sur le site compilé
// et les émulateurs, et le compte des lectures que Firestore facturerait à chacune.
import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import http from 'node:http';
import { homedir } from 'node:os';
import { after, before, test } from 'node:test';

const { hosting, firestore } = JSON.parse(readFileSync('firebase.json', 'utf8')).emulators;
export const site = `http://127.0.0.1:${hosting.port}`;
const relayPort = 8087;

/** Le moteur de l'essai : `NAVIGATEUR=firefox` ou `webkit` (celui de Safari) ; Chromium sans rien dire. */
export const engine = process.env.NAVIGATEUR || 'chromium';

/**
 * Ouvre ce navigateur, avec les bibliothèques d'installer-navigateurs.sh s'il a servi. [profile], un dossier : rend une fenêtre
 * ordinaire, qui y range son cache, au lieu d'un navigateur aux fenêtres privées (WebKit n'y garde aucun cache sur le disque).
 */
export async function launch(options = {}, profile) {
  const folder = `${homedir()}/navigateurs`;
  const lib = `${folder}/usr/lib/x86_64-linux-gnu`;
  let env = process.env;
  if (engine !== 'chromium' && existsSync(folder)) {
    // Playwright ne regarde que les bibliothèques du système. Lu à son chargement, d'où l'import tardif
    process.env.PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = '1';
    env = {
      ...process.env,
      LD_LIBRARY_PATH: lib,
      GIO_EXTRA_MODULES: `${lib}/gio/modules`,
      __EGL_VENDOR_LIBRARY_DIRS: `${folder}/usr/share/glvnd/egl_vendor.d`,
      LIBGL_ALWAYS_SOFTWARE: '1',
      // Un conteneur sans droits n'en laisse pas créer un second, et Firefox plante ; il n'ouvre ici que notre site
      MOZ_DISABLE_CONTENT_SANDBOX: '1',
    };
  }
  const { default: playwright } = await import('playwright');
  return profile ? playwright[engine].launchPersistentContext(profile, { ...options, env }) : playwright[engine].launch({ ...options, env });
}

/** Lectures par personne : ce que les réponses de Firestore contiennent, sans les règles, qui en coûtent d'autres. */
const reads = new Map();
const add = (who, count) => reads.set(who, (reads.get(who) ?? 0) + count);

/** Ce qu'une session de Listen a déjà reçu : les lectures (targets) répondues, et le numéro de chaque message. */
export const listenSession = () => ({ targets: new Set(), messages: new Set() });

/**
 * Une réponse de Listen : des morceaux « longueur, retour à la ligne, JSON », au fil de l'eau. [count] reçoit chaque lecture en plus.
 * Un flux qui tarde (machine chargée), le SDK l'abandonne et le rouvre dans la même session : les messages qu'il n'a pas confirmés
 * reviennent alors sous le même numéro. Ce n'est pas une nouvelle lecture.
 */
export function listenCounter(count, { targets, messages }) {
  const decoder = new TextDecoder();
  let left = '';
  return (chunk) => {
    left += decoder.decode(chunk, { stream: true });
    for (;;) {
      const [head] = left.split('\n', 1);
      const start = head.length + 1;
      if (!/^\d+$/.test(head) || left.length < start + Number(head)) return;
      const message = left.slice(start, start + Number(head));
      left = left.slice(start + Number(head));
      // Seules les réponses à un envoi, sans documents, ont autre chose que des couples [numéro, événements]
      const fresh = JSON.parse(message).filter((part) => part[1] && !messages.has(part[0]));
      for (const [number] of fresh) messages.add(number);
      for (const event of fresh.flatMap((part) => part[1])) {
        const change = event.documentChange ?? event.documentDelete;
        for (const target of change?.targetIds ?? change?.removedTargetIds ?? []) {
          // Le premier est déjà compté avec la demande : ne rien trouver coûte aussi 1
          if (targets.has(target)) count(1);
          targets.add(target);
        }
      }
    }
  };
}

/** Ce que Firestore refuse, son offre gratuite du jour épuisée : rien, 'writes' (les écritures seules) ou 'reads' (tout). */
let exhausted;
/** Comment il refuse une lecture : dans le flux de réponses, ou d'emblée. L'émulateur n'a pas de limite, et on ne sait pas laquelle vient. */
let refusal;
export function exhaust(what, how = 'flux') {
  exhausted = what;
  refusal = how;
}

const quotaError = { error: { code: 429, message: 'Quota exceeded.', status: 'RESOURCE_EXHAUSTED' } };

/** Répond à la place de l'émulateur si l'offre est épuisée ; faux s'il faut lui transmettre la demande. */
function refused(request, response) {
  if (!exhausted || request.method === 'OPTIONS') return false;
  const headers = { 'access-control-allow-origin': request.headers.origin ?? '*', 'access-control-allow-credentials': 'true' };
  if (request.url.includes('/Listen/')) {
    if (exhausted !== 'reads') return false;
    if (refusal === 'flux') {
      // La session s'ouvre, puis son flux ne donne que l'erreur
      if (request.method !== 'GET') return false;
      const message = JSON.stringify([[1, [quotaError]]]);
      response.writeHead(200, { ...headers, 'content-type': 'text/plain; charset=utf-8' });
      response.end(`${message.length}\n${message}`);
      return true;
    }
  } else if (!request.url.includes(':commit') && exhausted !== 'reads') return false;
  request.resume();
  response.writeHead(429, { ...headers, 'content-type': 'application/json' });
  response.end(JSON.stringify(quotaError));
  return true;
}

/** Entre les navigateurs et l'émulateur Firestore : laisse tout passer et compte, sauf offre épuisée ([exhaust]). */
async function relay() {
  const sessions = new Map();
  const server = http.createServer((request, response) => {
    if (refused(request, response)) return;
    const who = request.headers['x-personne'] ?? '?';
    const body = [];
    const forward = http.request(
      {
        host: '127.0.0.1', port: firestore.port, path: request.url, method: request.method,
        headers: { ...request.headers, 'accept-encoding': 'identity' },
        // Une connexion par demande : en réutiliser une que l'émulateur vient de fermer en perdrait une de temps en temps
        agent: false,
      },
      (answer) => {
        response.writeHead(answer.statusCode, answer.headers);
        if (request.url.includes('/Listen/')) {
          // Les numéros des lectures repartent de zéro à chaque page ouverte
          const session = new URL(request.url, site).searchParams.get('SID') ?? '';
          if (!sessions.has(session)) sessions.set(session, listenSession());
          answer.on('data', listenCounter((count) => add(who, count), sessions.get(session)));
        } else if (request.url.includes(':batchGet') && request.method === 'POST') {
          // Firefox demande d'abord la permission (OPTIONS), à laquelle la réponse est vide
          const chunks = [];
          answer.on('data', (chunk) => chunks.push(chunk));
          answer.on('end', () => {
            const found = Buffer.concat(chunks).toString();
            if (answer.statusCode === 200) add(who, JSON.parse(found).filter((one) => one.found ?? one.missing).length);
          });
        } else if (request.method === 'GET' && request.url.includes('/documents/') && [200, 404].includes(answer.statusCode)) {
          // Un document lu sans le SDK (readDirectly, lib/firebase_setup.dart)
          add(who, 1);
        }
        answer.pipe(response);
      },
    );
    request.on('data', (chunk) => body.push(chunk));
    request.on('end', () => {
      const sent = decodeURIComponent(Buffer.concat(body).toString());
      if (request.url.includes('/Listen/')) add(who, sent.match(/"addTarget"/g)?.length ?? 0);
    });
    forward.on('error', () => response.destroy());
    response.on('close', () => forward.destroy());
    request.pipe(forward);
  });
  await new Promise((ready) => server.listen(relayPort, '127.0.0.1', ready));
  return server;
}

/**
 * Une personne : son navigateur, vide au départ, et des gestes nommés comme à l'écran. L'appli est dessinée : elle se manie par
 * ce qu'elle dit aux lecteurs d'écran, toujours présent sur le web (main.dart).
 */
export class Person {
  constructor(name, page) {
    this.name = name;
    this.page = page;
    this.errors = [];
    // Pour comprendre un échec : ce que le navigateur a dit, avec l'heure
    this.log = [];
    const note = (text) => this.log.push(`${new Date().toISOString().slice(14, 23)} ${text.slice(0, 1500)}`);
    page.on('pageerror', (error) => {
      this.errors.push(error.message);
      note(error.stack || error.message);
    });
    page.on('console', (message) => ['error', 'warning'].includes(message.type()) && !message.text().includes('GL Driver') && note(message.text()));
    page.on('requestfailed', (request) => note(`${request.failure()?.errorText} ${request.url()}`));
  }

  /** Le nom exact, ou un motif. */
  button(name) {
    return this.page.getByRole('button', { name, exact: true });
  }

  /** Un choix dans un groupe : chaque moteur ne donne pas le même rôle à une puce de Flutter. */
  choice(name) {
    return this.page.getByRole('checkbox', { name }).or(this.page.getByRole('radio', { name })).or(this.button(name)).first();
  }

  /** Change d'onglet, et attend la fin du glissement : un appui pendant qu'il bouge se perdrait. */
  async tab(name) {
    await this.page.getByRole('tab', { name }).click();
    await this.page.getByRole('tab', { name, selected: true }).waitFor();
    await this.page.waitForTimeout(600);
  }

  /** Ce qui est à l'écran, tel qu'un lecteur d'écran le reçoit. */
  screen() {
    return this.page.locator('flt-semantics-host').ariaSnapshot({ timeout: 1000 }).catch(() => '(rien)');
  }

  /** De quoi comprendre un échec. */
  async report() {
    return `${this.name} voit :\n${await this.screen()}\net son navigateur a dit :\n${this.log.slice(-15).join('\n')}`;
  }

  /** Jusqu'en bas. */
  async scroll() {
    await this.page.mouse.move(200, 700);
    await this.page.mouse.wheel(0, 10_000);
    await this.page.waitForTimeout(500);
  }

  /** Défile à la molette, écran par écran, jusqu'à ce que [target] soit tout entier à l'écran ; [way] à -1 pour remonter. */
  async scrollTo(target, way = 1) {
    const { width, height } = this.page.viewportSize();
    await this.page.mouse.move(width / 2, height / 2);
    let last;
    for (let left = 40; left; left--) {
      // Présent mais lent à répondre (Firefox dessine ici sans carte graphique) : l'attendre, sinon on le dépasserait
      const box = await target.count() ? await target.first().boundingBox({ timeout: 5000 }).catch(() => null) : null;
      const end = box && box.y + Math.min(box.height, height / 2);
      // Le bouton du bas de l'accueil couvre le dernier dixième ; ailleurs, le bout de la page peut s'y trouver
      if (box && box.y >= 0 && (end <= height * 0.88 || (end <= height && box.y === last))) return;
      last = box?.y;
      // Déjà en partie visible : juste ce qu'il manque, sinon un grand élément passerait d'un côté à l'autre de l'écran
      const missing = box && box.y < height && box.y + box.height > 0 && (box.y + end) / 2 - height * 0.44;
      await this.page.mouse.wheel(0, missing ? Math.max(-0.4, Math.min(0.4, missing / height)) * height : way * height * 0.4);
      await this.page.waitForTimeout(300);
    }
    throw new Error('introuvable en défilant');
  }

  text(text) {
    return this.page.getByText(text).or(this.page.getByLabel(text)).first();
  }

  /** Ouvre une adresse comme à la première visite, puis attend [ready] à l'écran. */
  async open(path, ready) {
    await this.page.goto('about:blank');
    // Quatre navigateurs qui démarrent ensemble sur une machine occupée : plus de 20 s, sans que rien ne cloche
    await this.page.goto(`${site}/#${path}`, { timeout: 60_000 });
    await this.text(ready).waitFor({ timeout: 60_000 });
  }

  /** Tape dans un champ, à la place de ce qui y était. */
  async type(label, text) {
    const field = this.page.getByRole('textbox', { name: label });
    await field.focus();
    await field.press('ControlOrMeta+a');
    await this.page.keyboard.type(text);
  }

  /** Attend qu'un champ se choisisse tout seul : WebKit le fait un instant après l'avoir montré, et y taper avant se perdrait. */
  async focused(label) {
    await this.page.getByRole('textbox', { name: label }).and(this.page.locator(':focus')).waitFor();
  }

  /** Attend que le champ choisi contienne [text] : Flutter ne le donne à la page qu'un instant après l'avoir choisi. */
  async holds(label, text) {
    const field = this.page.getByRole('textbox', { name: label });
    for (let left = 20; left && (await field.inputValue()) !== text; left--) await this.page.waitForTimeout(250);
    assert.equal(await field.inputValue(), text);
  }

  /**
   * [type], puis relit : tapées sans attendre sur une machine chargée, des lettres se sont perdues une fois dans WebKit (« b » au lieu
   * de « bob »), et tout l'essai échouait plus loin. Le dit et recommence une fois : si cela revient souvent, chercher pourquoi.
   */
  async typeSurely(label, text) {
    await this.type(label, text);
    try {
      await this.holds(label, text);
    } catch (error) {
      console.log(`⚠ lettres perdues en tapant « ${text} » : ${error.message.split('\n')[0]}`);
      await this.type(label, text);
      await this.holds(label, text);
    }
  }

  /** Combien de lectures coûte [action], réponses tardives comprises. */
  async cost(action) {
    const before = reads.get(this.name) ?? 0;
    await action();
    let last;
    do {
      last = reads.get(this.name) ?? 0;
      // Les tendances se lisent sans le SDK, qui se charge ensuite : les autres lectures ne viennent qu'après lui
      await this.page.waitForTimeout(2500);
    } while (last !== (reads.get(this.name) ?? 0));
    return last - before;
  }
}

/** Le bandeau de l'émulateur couvre les onglets du bas ; il n'existe pas en ligne. */
export const hideBanner = (context) => context.addInitScript(() => addEventListener('DOMContentLoaded', () => {
  document.head.appendChild(document.createElement('style')).textContent = '.firebase-emulator-warning { display: none; }';
}));

/** Un navigateur neuf pour [name], dont les lectures passent par le relais ; [options] de Playwright : un écran tactile… */
export async function visit(browser, name, options = {}) {
  const context = await browser.newContext({
    viewport: { width: 400, height: 1400 },
    locale: 'fr-FR',
    // Dans WebKit, les demandes d'une page qui en a un échappent au relais, donc au compte (essai.hors-ligne.js l'essaie)
    serviceWorkers: engine === 'webkit' ? 'block' : 'allow',
    ...options,
  });
  context.setDefaultTimeout(20_000);
  await hideBanner(context);
  await context.route(`http://127.0.0.1:${firestore.port}/**`, (route) => {
    const request = route.request();
    return route.continue({
      url: request.url().replace(`:${firestore.port}/`, `:${relayPort}/`),
      headers: { ...request.headers(), 'x-personne': name },
    });
  });
  return new Person(name, await context.newPage());
}

async function people(names) {
  const server = await relay();
  await fetch(`http://127.0.0.1:${firestore.port}/emulator/v1/projects/demo-edelsten/databases/(default)/documents`, { method: 'DELETE' });
  // Tout juste lancé, l'émulateur met plus de 10 s à lire ses règles, et l'appli se croirait hors ligne
  await fetch(`http://127.0.0.1:${firestore.port}/v1/projects/demo-edelsten/databases/(default)/documents/trends/all`);
  const browser = await launch();
  const all = [];
  for (const name of names) {
    all.push(await visit(browser, name));
  }
  return {
    all,
    close: async () => {
      await browser.close();
      server.closeAllConnections();
      server.close();
    },
  };
}

/** Lit ou remplit l'émulateur sans passer par les règles. */
export async function database(path, { method = 'GET', body } = {}) {
  const response = await fetch(
    `http://127.0.0.1:${firestore.port}/v1/projects/demo-edelsten/databases/(default)/documents${path}`,
    { method, headers: { authorization: 'Bearer owner' }, body: body && JSON.stringify(body) },
  );
  if (!response.ok && response.status !== 404) throw new Error(`${path} : ${await response.text()}`);
  return response.json();
}

/**
 * Les personnes d'un fichier d'essai et ses étapes. Chaque étape part de la précédente, donc rien après un échec, qui montre
 * alors ce que chacun a sous les yeux.
 */
export function scenario(...names) {
  const everyone = [];
  let close;
  let failed = false;
  before(async () => {
    const opened = await people(names);
    everyone.push(...opened.all);
    close = opened.close;
  });
  after(() => close?.());
  const step = (name, run) => test(name, async (context) => {
    if (failed) return context.skip('une étape d’avant a échoué');
    try {
      await run(context, ...everyone);
      assert.deepEqual(everyone.flatMap((person) => person.errors), [], 'erreurs dans les navigateurs');
    } catch (error) {
      failed = true;
      for (const person of everyone) {
        context.diagnostic(await person.report());
      }
      throw error;
    }
  });
  return step;
}

export const together = (persons, action) => Promise.all(persons.map(action));

/** Les documents d'une liste, en valeurs simples. */
export const list = async (path) =>
  ((await database(path)).documents ?? []).map(({ fields }) =>
    Object.fromEntries(Object.entries(fields).map(([name, value]) => [name, Object.values(value)[0]])));
/** Les tendances du quartz, mots et chakras ensemble. */
export const trends = async () => {
  const stones = (await database('/trends/all')).fields?.stones.mapValue.fields ?? {};
  const { people: count, words } = stones.quartz?.mapValue.fields ?? {};
  return {
    people: Number(count?.integerValue ?? 0),
    ...Object.fromEntries(Object.entries(words?.mapValue.fields ?? {})
      .map(([word, value]) => [word, Number(value.integerValue)]).filter(([, value]) => value)),
  };
};

/**
 * Remplit la fiche [path] (/stones/…) de 45 ressentis, du moins voté et dernier écrit (0) au plus voté : elle montre d'abord 30
 * d'entre eux, de 25 à 44 et de 0 à 9. Les tendances de toutes les pierres sont remplacées.
 */
export async function manyFeelings(path) {
  await together([...Array(45).keys()], (i) => {
    const words = i === 12 || i === 20 ? 'sommeil' : 'calme';
    return database(`${path}/feelings/essai${String(i).padStart(15, '0')}`, {
      method: 'PATCH',
      body: {
        fields: {
          author: { stringValue: 'Essai' },
          words: { arrayValue: { values: [{ stringValue: words }] } },
          ...(i === 15 && { chakras: { arrayValue: { values: [{ stringValue: 'coeur' }] } } }),
          text: { stringValue: `Texte ${i}.` },
          date: { timestampValue: new Date(Date.UTC(2026, 5, 60 - i)).toISOString() },
          votes: { integerValue: String(i) },
          reports: { integerValue: '0' },
          hidden: { booleanValue: false },
        },
      },
    });
  });
  const stone = path.split('/').at(-1);
  const count = (value) => ({ integerValue: String(value) });
  await database('/trends/all', {
    method: 'PATCH',
    body: {
      fields: {
        stone: { stringValue: stone },
        stones: { mapValue: { fields: { [stone]: { mapValue: { fields: {
          people: count(60), words: { mapValue: { fields: { calme: count(50), sommeil: count(10), coeur: count(5) } } },
        } } } } } },
      },
    },
  });
}

/** Dire son ressenti, depuis la fiche. */
export async function write(person, words, text, chakras = []) {
  await person.button('Dire mon ressenti').click();
  for (const word of [...words, ...chakras]) await person.page.getByRole('checkbox', { name: word }).click();
  await person.typeSurely(/Avec tes mots/, text);
  await person.typeSurely('Pseudo', person.name);
  await person.button('Publier').click();
  await person.text(`${person.name} (toi)`).waitFor();
}

/** « Mes ressentis », puis « Tout effacer » ; rend le nombre de lectures de l'écran. */
export async function eraseAll(person) {
  const cost = await person.cost(async () => {
    await person.open('/my-feelings', /Supprimer mon ressenti|Retirer mon|Tout effacer/);
    // Tout en bas : hors de l'écran d'un téléphone dès quelques ressentis
    await person.scrollTo(person.button('Tout effacer'));
  });
  await person.button('Tout effacer').click();
  await person.button('Tout effacer').last().click();
  await person.text('Tout est effacé.').waitFor();
  return cost;
}
