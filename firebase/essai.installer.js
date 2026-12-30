// Proposer d'installer l'appli, dans Chromium, sur le site compilé dans public/ : npm run essai-installer. En
// navigation privée, comme ici, le navigateur ne propose pas l'installation : l'essai prête son événement à la page. Rien ne sort vers un autre site que
// Google (moteur de dessin, polices, code de Firebase).
import assert from 'node:assert/strict';
import { mkdirSync } from 'node:fs';
import { after, before, test } from 'node:test';
import { launch, Person, site } from './navigateur.js';

const iphone = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1';
const button = 'Installer l’appli';
const byHand = 'Mettre sur l’écran d’accueil';
const allowed = [new URL(site).hostname, 'www.gstatic.com', 'fonts.gstatic.com'];
/** CAPTURES=dossier : une image de chaque visite. */
const shots = process.env.CAPTURES;

let browser;
before(async () => (browser = await launch()));
after(() => browser?.close());

/** Un visiteur neuf, sur un petit téléphone, l'accueil ouvert ; [setup] tourne dans la page avant tout le reste. */
async function visit(t, { userAgent, setup } = {}) {
  const context = await browser.newContext({ viewport: { width: 360, height: 740 }, locale: 'fr-FR', userAgent });
  t.after(() => context.close());
  context.setDefaultTimeout(20_000);
  await context.route((url) => !allowed.includes(url.hostname), (route) => route.abort());
  if (setup) await context.addInitScript(setup);
  const visitor = new Person('Le visiteur', await context.newPage());
  await visitor.open('/', 'Ouvrir le grimoire');
  return visitor;
}

const offer = () => {
  const event = new Event('beforeinstallprompt', { cancelable: true });
  event.prompt = () => {
    window.asked = (window.asked ?? 0) + 1;
    window.active = navigator.userActivation.isActive;
    return Promise.resolve({ outcome: 'accepted' });
  };
  dispatchEvent(event);
  window.silenced = event.defaultPrevented;
};

async function look(visitor, name) {
  if (!shots) return;
  mkdirSync(shots, { recursive: true });
  await visitor.page.waitForTimeout(1500);
  await visitor.page.screenshot({ path: `${shots}/installer-${name}.png` });
}

/** Rien proposé, une fois l'accueil bien en place. */
async function nothing(visitor) {
  await visitor.page.waitForTimeout(1500);
  assert.equal(await visitor.button(button).count(), 0);
  assert.equal(await visitor.button(byHand).count(), 0);
  assert.deepEqual(visitor.errors, []);
}

test('proposée avant que l’appli soit là : le bouton pose la question du navigateur, une fois', async (t) => {
  const visitor = await visit(t, { setup: `addEventListener('DOMContentLoaded', ${offer})` });
  await visitor.button(button).waitFor();
  await look(visitor, 'bouton');
  await visitor.button(button).click();
  await visitor.button(button).waitFor({ state: 'detached' });
  assert.deepEqual(await visitor.page.evaluate(() => [window.asked, window.active, window.silenced]), [1, true, true]);
  await nothing(visitor);
});

test('proposée plus tard, puis installée depuis le menu du navigateur : le bouton vient, puis part', async (t) => {
  const visitor = await visit(t);
  await nothing(visitor);
  await visitor.page.evaluate(offer);
  await visitor.button(button).waitFor();
  await visitor.page.evaluate(() => dispatchEvent(new Event('appinstalled')));
  await visitor.button(button).waitFor({ state: 'detached' });
  await nothing(visitor);
});

test('iPhone : la marche à suivre, puis masquée pour de bon', async (t) => {
  const visitor = await visit(t, { userAgent: iphone });
  await visitor.button(byHand).waitFor();
  await look(visitor, 'iphone');
  await visitor.button(byHand).click();
  await visitor.text(/Touche Partager/).waitFor();
  await look(visitor, 'marche');
  await visitor.button('Compris').click();
  await visitor.button('Ne plus proposer d’installer').click();
  await visitor.button(byHand).waitFor({ state: 'detached' });
  await visitor.page.reload();
  await visitor.text('Ouvrir le grimoire').waitFor();
  await nothing(visitor);
});

test('iPhone, appli ouverte depuis l’écran d’accueil : rien', async (t) => {
  await nothing(await visit(t, {
    userAgent: iphone,
    setup: () => Object.defineProperty(navigator, 'standalone', { value: true }),
  }));
});

test('appli installée, autres téléphones : rien, même si le navigateur propose', async (t) => {
  const visitor = await visit(t, {
    setup: () => {
      const ask = window.matchMedia.bind(window);
      window.matchMedia = (query) => (query.includes('standalone') ? { matches: true } : ask(query));
    },
  });
  await visitor.page.evaluate(offer);
  await nothing(visitor);
});
