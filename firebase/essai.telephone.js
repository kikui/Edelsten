// La visite d'un petit téléphone : au doigt, clavier ouvert, réseau lent. Lancer : npm run essai-telephone (voir docs/essais.md).
// Dans Chromium, un Android. NAVIGATEUR=firefox : un Android aussi, webkit : un iPhone ; les deux sans le réseau lent, que Playwright
// n'y imite pas.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdirSync } from 'node:fs';
import { engine, list, manyFeelings, scenario, site, visit, write } from './navigateur.js';

const scene = scenario('bob');
/** Une étape ; ratée, elle montre aussi ce qu'Ana a sous les yeux, elle qui arrive après les autres. */
const step = (name, run) => scene(name, async (context, bob) => {
  try {
    await run(context, bob);
  } catch (error) {
    if (ana) context.diagnostic(await ana.report());
    await look().catch(() => {});
    throw error;
  }
});
const chromium = engine === 'chromium';
let screen = { width: 360, height: 640 };
/** La hauteur du clavier, debout puis couché : il prend alors presque tout ce que la barre d'adresse laisse. */
const keyboards = { upright: 280, lying: 190 };
const keyboard = () => (screen.width > screen.height ? keyboards.lying : keyboards.upright);

/** CAPTURES=dossier : une image de chaque moment, le clavier en rouge. */
const shots = process.env.CAPTURES;
let count = 0;

let ana;
let page;
let cdp;

/** Joué dans la page, avant l'appli : le clavier du téléphone et son menu de partage, que ce navigateur n'a pas. */
function phone({ upright, lying }) {
  // Flutter reconnaît un iPhone à cela, que l'imitation de Playwright ne change pas
  if (/iPhone/.test(navigator.userAgent)) Object.defineProperty(Navigator.prototype, 'platform', { get: () => 'iPhone' });
  let open = false;
  // Tourné, le téléphone change aussitôt de clavier
  const taken = () => (open ? (innerWidth > innerHeight ? lying : upright) : 0);
  Object.defineProperty(window, 'keyboard', { get: taken });
  const real = Object.getOwnPropertyDescriptor(VisualViewport.prototype, 'height');
  // Un vrai clavier ne réduit que cette hauteur-là : c'est elle que Flutter regarde
  Object.defineProperty(VisualViewport.prototype, 'height', { get() { return real.get.call(this) - taken(); } });
  const update = () => setTimeout(() => {
    const field = document.activeElement;
    const typing = field?.tagName === 'TEXTAREA' || (field?.tagName === 'INPUT' && ['text', 'url', 'search'].includes(field.type));
    if (open === typing) return;
    open = typing;
    visualViewport.dispatchEvent(new Event('resize'));
  }, 150);
  addEventListener('focusin', update, true);
  addEventListener('focusout', update, true);
  window.shared = [];
  navigator.canShare = () => true;
  navigator.share = async (data) => {
    // Comme un vrai navigateur, qui refuse hors d'un appui
    if (navigator.userActivation && !navigator.userActivation.isActive) throw new DOMException('', 'NotAllowedError');
    window.shared.push(data);
  };
}

const typing = () => page.evaluate(() => window.keyboard ?? 0);

async function look() {
  if (!shots) return;
  mkdirSync(shots, { recursive: true });
  await page.waitForTimeout(600);
  await page.evaluate((height) => {
    const red = document.body.appendChild(document.createElement('div'));
    red.id = 'red';
    red.style = `position:fixed;inset:auto 0 0;height:${height}px;background:#c22c;z-index:9999;pointer-events:none`;
  }, await typing());
  await page.screenshot({ path: `${shots}/telephone-${engine}-${String(++count).padStart(2, '0')}.png` });
  await page.evaluate(() => document.getElementById('red').remove());
}

/** Attend que [target] ne bouge plus, et rend sa place, entière à l'écran et au-dessus du clavier. */
async function place(target) {
  await target.first().waitFor();
  let box;
  for (let left = 25; left; left--) {
    const last = box;
    box = await target.first().boundingBox();
    if (box && last && box.y === last.y && box.height === last.height) break;
    await page.waitForTimeout(150);
  }
  const bottom = screen.height - await typing();
  assert.ok(box.y >= 0 && box.y + box.height <= bottom + 1, `${target} : de ${box.y} à ${box.y + box.height}, visible jusqu'à ${bottom}`);
  assert.ok(box.x >= 0 && box.x + box.width <= screen.width + 1, `${target} : de ${box.x} à ${box.x + box.width} en largeur, sur ${screen.width}`);
  return box;
}

/** Un appui du doigt, là où [target] se voit : jamais de défilement caché, à la différence de `tap`. */
async function touch(target) {
  const box = await place(target);
  const [x, y] = [box.x + box.width / 2, box.y + box.height / 2];
  if (!chromium) return page.touchscreen.tap(x, y);
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
  await page.waitForTimeout(90);
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
}

/** Fait glisser le doigt de [distance], vers le haut si elle est négative. */
async function swipe(distance, from = 330) {
  // Couché, le texte est à droite
  const across = screen.width > screen.height ? screen.width * 0.6 : 180;
  if (chromium) {
    await cdp.send('Input.synthesizeScrollGesture', { x: across, y: from, yDistance: distance, gestureSourceType: 'touch', speed: 900 });
  } else {
    await page.evaluate(async ([distance, from, across]) => {
      const send = (type, y) => document.elementFromPoint(across, Math.max(1, Math.min(innerHeight - 1, y))).dispatchEvent(new PointerEvent(type, {
        pointerId: 7, pointerType: 'touch', isPrimary: true, bubbles: true, cancelable: true, composed: true,
        clientX: across, clientY: y, button: type === 'pointermove' ? -1 : 0, buttons: type === 'pointerup' ? 0 : 1,
      }));
      send('pointerdown', from);
      for (let step = 1; step <= 15; step++) {
        await new Promise((next) => setTimeout(next, 16));
        send('pointermove', from + (distance * step) / 15);
      }
      send('pointerup', from + distance);
    }, [distance, from, across]);
  }
  await page.waitForTimeout(600);
}

/** Fait défiler au doigt jusqu'à ce que [target] soit entier, entre [top] et le clavier. */
async function swipeTo(target, { top = 0, way = -1 } = {}) {
  for (let left = 25; left; left--) {
    const bottom = screen.height - await typing();
    const box = await target.count() ? await target.first().boundingBox() : null;
    if (box && box.y >= top && box.y + box.height <= bottom) return;
    const direction = !box ? way : box.y < top ? 1 : -1;
    // Couché, clavier ouvert, il ne reste qu'une centaine de pixels où poser le doigt
    if (bottom < 200) await swipe((direction * bottom) / 2, bottom / 2 - (direction * bottom) / 4);
    else await swipe(direction * 130, bottom - 150);
  }
  throw new Error(`${target} : introuvable en défilant`);
}

/** Attend le champ et le clavier, comme un doigt : dans les premiers instants, plus longs sur une machine chargée, Flutter perd sur iPhone ce qu'une machine tape. */
async function ready(label) {
  await ana.focused(label);
  await page.waitForFunction((height) => window.keyboard === height, keyboard());
  await page.waitForTimeout(400);
}

/** Tourne le téléphone, et attend que l'appli se soit rangée. */
async function turn(size) {
  screen = size;
  await page.setViewportSize(size);
  await page.waitForTimeout(800);
}

const field = (name) => page.getByRole('textbox', { name });

/** Le champ [label] ne dépasse pas sur les côtés : la page a bien la largeur de l'écran. */
async function inside(label) {
  const { x, width } = await field(label).boundingBox();
  assert.ok(x >= 0 && x + width <= screen.width + 1, `${label} : de ${x} à ${x + width} en largeur, sur ${screen.width}`);
}

/** Redresse le téléphone puis le recouche, clavier ouvert : le champ [label] garde [text], que WebKit vidait s'il changeait de place. */
async function turnTyping(label, text) {
  const lying = screen;
  for (const size of [{ width: 360, height: 640 }, lying]) {
    await turn(size);
    await ready(label);
    await ana.holds(label, text);
    await look();
    await inside(label);
  }
}

step('ouvrir l’appli sur un réseau lent, et descendre au doigt', async (context, bob) => {
  await bob.open('/stones/ruby', /Personne n’a encore/);
  await write(bob, ['Calme', 'Courage'], 'Avant un entretien', ['Racine']);
  ana = await visit(bob.page.context().browser(), 'ana', {
    viewport: screen, hasTouch: true, deviceScaleFactor: 2,
    // Playwright refuse cette option à Firefox
    ...(engine !== 'firefox' && { isMobile: true }),
    userAgent: {
      chromium: 'Mozilla/5.0 (Linux; Android 16; Pixel 10) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Mobile Safari/537.36',
      firefox: 'Mozilla/5.0 (Android 16; Mobile; rv:162.0) Gecko/162.0 Firefox/162.0',
      webkit: 'Mozilla/5.0 (iPhone; CPU iPhone OS 19_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/19.0 Mobile/15E148 Safari/604.1',
    }[engine],
  });
  page = ana.page;
  await page.addInitScript(phone, keyboards);
  if (chromium) {
    cdp = await page.context().newCDPSession(page);
    // Une 3G ordinaire : 0,4 s avant chaque réponse, 1,6 Mbit/s
    await cdp.send('Network.emulateNetworkConditions', { offline: false, latency: 400, downloadThroughput: 200_000, uploadThroughput: 60_000 });
  }
  const start = Date.now();
  await page.goto(`${site}/#/`, { waitUntil: 'commit' });
  await page.locator('#splash').waitFor();
  context.diagnostic(`écran d’ouverture : ${Date.now() - start} ms`);
  await ana.text('Ouvrir le grimoire').waitFor({ timeout: 60_000 });
  context.diagnostic(`accueil : ${Date.now() - start} ms, fichiers non compressés`);
  await swipeTo(ana.text(/Avant un entretien/));
  await look();
});

step('chercher une pierre, le clavier ouvert', async () => {
  await touch(ana.button('Ouvrir le grimoire'));
  await touch(ana.button('Rechercher'));
  await ready(/Nom de la pierre/);
  await page.keyboard.type('rub');
  await place(ana.button('Rubis'));
  assert.equal(await typing(), keyboard());
  await look();
  await touch(ana.button('Rubis'));
  await touch(ana.button(/^Rubis, /));
  await page.waitForURL(/#\/stones\/ruby$/);
  // Le clavier est parti avec le champ
  assert.equal(await typing(), 0);
});

step('lire plus bas agrandit la fiche, et la carte votée reste à l’écran', async (context) => {
  const tab = page.getByRole('tab', { name: 'Ressentis' });
  const { y: low } = await place(tab);
  await swipe(-90, 560);
  const { y: high } = await place(tab);
  assert.ok(high < low - 80, `onglets à ${low}, puis ${high}`);
  const vote = ana.button(/Pareil pour moi/);
  await swipeTo(vote, { top: high + 60 });
  const before = await place(vote);
  const start = Date.now();
  await touch(vote);
  await page.getByRole('switch', { name: /Avant un entretien/, checked: true }).waitFor();
  const shown = Date.now() - start;
  context.diagnostic(`vote visible : ${shown} ms`);
  // Sans carte graphique, Firefox met parfois plus longtemps à dessiner, et n'a pas de réseau lent à attendre
  if (engine !== 'firefox') assert.ok(shown < 2000, 'le vote se voit sans attendre le réseau');
  await look();
  // Les tendances, relues après le vote, prennent leur place au-dessus
  await page.getByRole('switch', { name: /^Courage/ }).waitFor({ state: 'attached' });
  context.diagnostic(`tendances relues : ${Date.now() - start} ms`);
  const after = await place(vote);
  // La fin de la page, juste dessous, peut le faire descendre un peu : `feelings_views_test.dart` contrôle le reste au pixel près
  assert.ok(Math.abs(after.y - before.y) < 60, `le vote était à ${before.y}, puis à ${after.y}`);
  await look();
});

step('coucher le téléphone : la photo à gauche, le texte sur toute la hauteur', async (context) => {
  const upright = screen;
  const tab = (name) => page.getByRole('tab', { name });
  const reads = await ana.cost(async () => {
    await turn({ width: 740, height: 360 });
    const { x, y, height } = await place(tab('Ressentis'));
    context.diagnostic(`texte : ${screen.height - y - height} px de haut sur ${screen.height}`);
    assert.ok(x > 250 && y < 10 && screen.height - y - height > 290, `onglets à ${x}, ${y}`);
    // Les boutons de la fiche restent sur la photo
    for (const name of ['Retour', 'Partager']) {
      const box = await place(ana.button(name));
      assert.ok(box.x + box.width <= x, `${name} : jusqu'à ${box.x + box.width}`);
    }
    await look();
    // Le doigt, sur le texte, le fait défiler
    const say = ana.button('Dire mon ressenti');
    const before = await place(say);
    await swipe(90, 180);
    const after = await place(say);
    assert.ok(after.y > before.y + 40, `défilé de ${after.y - before.y} px`);
    await look();
    await touch(tab('Histoires'));
    await page.getByRole('tab', { name: 'Histoires', selected: true }).waitFor();
    await look();
    // Un petit iPhone, dont la barre d'adresse prend encore de la hauteur
    // Tourné sans attendre la fin du glissement : l'onglet touché doit rester choisi
    await turn({ width: 568, height: 260 });
    await place(ana.button('Partager'));
    await look();
    await turn(upright);
    await page.getByRole('tab', { name: 'Histoires', selected: true }).waitFor();
    await touch(tab('Ressentis'));
    await page.getByRole('tab', { name: 'Ressentis', selected: true }).waitFor();
    await page.waitForTimeout(600);
  });
  assert.equal(reads, 0, 'tourner le téléphone ne relit rien');
});

const long = 'Je la garde en poche les jours de grand oral. '.repeat(5).trim();
step('écrire son ressenti, le clavier ouvert', async () => {
  await swipeTo(ana.button('Dire mon ressenti'), { top: 230, way: 1 });
  await touch(ana.button('Dire mon ressenti'));
  await touch(page.getByRole('checkbox', { name: 'Confiance' }));
  await swipeTo(field(/Avec tes mots/), { top: 60 });
  await touch(field(/Avec tes mots/));
  await ready(/Avec tes mots/);
  await page.keyboard.type(long);
  await look();
  // Le doigt fait défiler même posé sur le texte
  await swipeTo(field('Pseudo'), { top: 60 });
  await touch(field('Pseudo'));
  await ready('Pseudo');
  await page.keyboard.type('ana');
  assert.equal(await typing(), keyboard());
  await swipeTo(ana.button('Publier'), { top: 60 });
  await look();
  await touch(ana.button('Publier'));
  if (chromium) await ana.button('Publication…').waitFor();
  await ana.text('ana (toi)').waitFor();
  await page.waitForTimeout(1000);
  assert.equal(await typing(), 0);
  await look();
  assert.ok((await list('/stones/ruby/feelings')).some(({ text }) => text === long));
});

step('partager la fiche, puis écrire une longue note et la partager', async () => {
  await touch(ana.button('Partager'));
  await page.waitForFunction(() => window.shared.length === 1);
  assert.deepEqual(await page.evaluate(() => window.shared), [{ url: `${site}/pierre/ruby.html` }]);
  await touch(ana.button(/^Mes notes/));
  await touch(ana.button('Nouvelle note'));
  await ready('Ta note');
  for (let line = 1; line <= 12; line++) {
    await page.keyboard.type(`Ligne ${line}`);
    if (line < 12) await page.keyboard.press('Enter');
  }
  assert.equal(await typing(), keyboard());
  await look();
  await swipeTo(ana.button('Enregistrer'), { top: 60 });
  await touch(ana.button('Enregistrer'));
  await touch(ana.button('Partager la note'));
  await page.waitForFunction(() => window.shared.length === 2);
  assert.match(await page.evaluate(() => window.shared[1].text), /^Ligne 1\n.*Ligne 12\n\nPierre : Rubis$/s);
  assert.equal(await typing(), 0);
  await look();
});

step('demander une pierre : le clavier s’en va et ne revient pas', async () => {
  await ana.open('/requests', 'Pierres demandées');
  await touch(field('Nom de la pierre'));
  await ready('Nom de la pierre');
  await page.keyboard.type('Pierre de lave');
  await touch(ana.button('Demander cette pierre'));
  await ana.text(/est demandée, merci/).waitFor();
  await page.waitForTimeout(1000);
  assert.equal(await typing(), 0);
  await swipeTo(ana.button(/Je la veux aussi/));
  await look();
});

/** Ce qui se voit du champ [label], entre le haut de l'écran et le clavier. */
async function seen(label) {
  const { y, height } = await field(label).boundingBox();
  return Math.min(y + height, screen.height - await typing()) - Math.max(y, 0);
}

step('téléphone couché, écrire son ressenti, le clavier ouvert', async (context) => {
  // Un Android, sa barre d'adresse montrée
  await turn({ width: 740, height: 300 });
  await ana.open('/stones/amethyst', /Personne n’a encore/);
  await swipeTo(ana.button('Dire mon ressenti'), { top: 60 });
  await touch(ana.button('Dire mon ressenti'));
  await touch(page.getByRole('checkbox', { name: 'Confiance' }));
  await look();
  await swipeTo(field(/Avec tes mots/), { top: 0 });
  await touch(field(/Avec tes mots/));
  await ready(/Avec tes mots/);
  await page.keyboard.type(long);
  await page.waitForTimeout(500);
  await look();
  const height = await seen(/Avec tes mots/);
  context.diagnostic(`champ : ${Math.round(height)} px visibles sur ${screen.height - keyboard()}`);
  assert.ok(height > 80, `${height} px du champ`);
  // Le bouton se voit sans rien faire défiler ; il attend le pseudo
  await place(ana.button('Publier'));
  // Le doigt posé sur le long texte mène au champ suivant
  await swipeTo(field('Pseudo'));
  await touch(field('Pseudo'));
  await ready('Pseudo');
  // Il retient celui du ressenti d'avant
  await ana.holds('Pseudo', 'ana');
  await look();
  await touch(ana.button('Publier'));
  await ana.text('ana (toi)').waitFor();
  await page.waitForTimeout(1000);
  assert.equal(await typing(), 0);
  assert.ok((await list('/stones/amethyst/feelings')).some(({ text }) => text === long));
});

step('téléphone couché, écrire une note, et le redresser sans fermer le clavier', async (context) => {
  const upright = { width: 360, height: 640 };
  // Le plus petit iPhone
  await turn({ width: 568, height: 290 });
  await ana.open('/notes', 'Mes notes');
  await touch(ana.button('Nouvelle note'));
  await ready('Ta note');
  await look();
  for (let line = 1; line <= 12; line++) {
    await page.keyboard.type(`Couché ${line}`);
    if (line < 12) await page.keyboard.press('Enter');
  }
  await page.waitForTimeout(500);
  await look();
  const height = await seen('Ta note');
  context.diagnostic(`champ : ${Math.round(height)} px visibles sur ${screen.height - keyboard()}`);
  assert.ok(height > 80, `${height} px du champ`);
  await place(ana.button('Enregistrer'));
  // Firefox, lent ici, pose parfois ce doigt hors du champ, ce qui ferme le clavier : il le fait plus loin, en choisissant une pierre
  if (engine !== 'firefox') await swipeTo(ana.button('Lier à une pierre'));
  await look();
  await turn(upright);
  await ready('Ta note');
  await page.keyboard.type(', puis debout');
  await look();
  // Redressée, la page reprend la largeur du téléphone, clavier ouvert
  await inside('Ta note');
  await turn({ width: 568, height: 290 });
  await ready('Ta note');
  await touch(ana.button('Enregistrer'));
  await ana.text(/Couché 1/).waitFor();
  await page.waitForTimeout(1000);
  assert.equal(await typing(), 0);
  await look();
  assert.ok((await page.evaluate(() => JSON.stringify(localStorage))).includes('Couché 12, puis debout'));
  await turn(upright);
});

/** Le champ [label], entier et au-dessus du clavier, sans l'étiquette de Flutter, qui dépasse. */
async function clear(label) {
  await ready(label);
  await page.waitForTimeout(400);
  const height = await seen(label);
  assert.ok(height > 20, `${label} : ${height} px visibles`);
}

step('téléphone couché, proposer une correction, le clavier ouvert', async () => {
  await turn({ width: 740, height: 300 });
  await ana.open('/stones/amethyst', 'Ressentis');
  await touch(page.getByRole('tab', { name: 'Résumé' }));
  await page.getByRole('tab', { name: 'Résumé', selected: true }).waitFor();
  await page.waitForTimeout(600);
  await swipeTo(ana.button('Proposer une correction'), { top: 60 });
  await touch(ana.button('Proposer une correction'));
  await swipeTo(ana.choice('Étymologie'));
  await touch(ana.choice('Étymologie'));
  const value = /Ce qu’il faudrait lire/;
  await swipeTo(field(value));
  await touch(field(value));
  await clear(value);
  await page.keyboard.type(' Un essai.');
  await look();
  await place(ana.button('Publier'));
  const source = /Source/;
  await swipeTo(field(source));
  await touch(field(source));
  await clear(source);
  await page.keyboard.type('https://fr.wikipedia.org/wiki/Améthyste');
  await look();
  await swipeTo(field('Pseudo'));
  await touch(field('Pseudo'));
  await clear('Pseudo');
  await ana.holds('Pseudo', 'ana');
  await look();
  await touch(ana.button('Publier'));
  await ana.text(/Encore 3 approbations/).waitFor();
  await page.waitForTimeout(1000);
  assert.equal(await typing(), 0);
  assert.equal((await list('/stones/amethyst/corrections')).length, 1);
});

step('téléphone couché, proposer une photo, le clavier ouvert', async () => {
  // Commons, imité : essai.photos.js essaie le vrai
  const [file, hash] = ['Essai.jpg', createHash('md5').update('Essai.jpg').digest('hex')];
  await page.context().route('https://commons.wikimedia.org/w/api.php**', (route) => route.fulfill({
    headers: { 'access-control-allow-origin': '*' },
    json: { query: { pages: [{
      title: `File:${file}`,
      imageinfo: [{
        width: 2000,
        thumburl: `https://thumb.wikimedia.org/wikipedia/commons/thumb/${hash[0]}/${hash.slice(0, 2)}/${file}/500px-${file}`,
        extmetadata: { Artist: { value: 'Une photographe' }, LicenseShortName: { value: 'CC BY-SA 4.0' } },
      }],
    }] } },
  }));
  await page.context().route(`https://*.wikimedia.org/wikipedia/**/*${file}`, (route) => route.fulfill({
    headers: { 'access-control-allow-origin': '*' }, contentType: 'image/jpeg', path: '../assets/images/stones/amethyst.jpg',
  }));
  await touch(page.getByRole('tab', { name: 'Photos' }));
  await page.getByRole('tab', { name: 'Photos', selected: true }).waitFor();
  await page.waitForTimeout(600);
  await swipeTo(ana.button('Proposer une photo'), { top: 60 });
  await touch(ana.button('Proposer une photo'));
  const link = /Le lien de la photo/;
  await swipeTo(field(link));
  await touch(field(link));
  await clear(link);
  await page.keyboard.type('https://commons.wikimedia.org/wiki/File:Essai.jpg');
  await look();
  await touch(ana.button('Chercher la photo'));
  // Le bouton devient celui de la photo trouvée
  await ana.button('Publier').waitFor();
  await page.waitForTimeout(1000);
  assert.equal(await typing(), 0);
  await look();
  await swipeTo(ana.text(/Une photographe, CC BY-SA 4\.0/));
  await swipeTo(field('Pseudo'));
  await touch(field('Pseudo'));
  await clear('Pseudo');
  await look();
  await touch(ana.button('Publier'));
  await ana.button('Publier').waitFor({ state: 'detached' });
  await page.waitForTimeout(1000);
  assert.equal(await typing(), 0);
  assert.equal((await list('/stones/amethyst/corrections')).length, 2);
});

step('téléphone couché, demander une pierre, le clavier ouvert', async () => {
  // Le plus petit iPhone
  await turn({ width: 568, height: 290 });
  await ana.open('/requests', 'Pierres demandées');
  await look();
  const name = 'Nom de la pierre';
  await swipeTo(field(name));
  await touch(field(name));
  await clear(name);
  await page.keyboard.type('Pierre de lune');
  await look();
  await turnTyping(name, 'Pierre de lune');
  await page.keyboard.type(' noire');
  await touch(ana.button('Demander cette pierre'));
  await ana.text(/« Pierre de lune noire » est demandée, merci/).waitFor();
  await page.waitForTimeout(1000);
  assert.equal(await typing(), 0);
  await place(ana.button('Retour'));
  await look();
});

step('téléphone couché, chercher une pierre par son nom, le clavier ouvert', async () => {
  // Le plus petit iPhone
  await turn({ width: 568, height: 290 });
  // Pour la lier à une note
  await ana.open('/notes', 'Mes notes');
  await touch(ana.button('Nouvelle note'));
  await ready('Ta note');
  await swipeTo(ana.button('Lier à une pierre'));
  await touch(ana.button('Lier à une pierre'));
  const name = 'Nom de la pierre';
  await swipeTo(field(name));
  await touch(field(name));
  await clear(name);
  await page.keyboard.type('rub');
  await place(ana.button('Rubis'));
  await look();
  await turnTyping(name, 'rub');
  await page.keyboard.type('is');
  await page.waitForTimeout(500);
  await touch(ana.button('Rubis'));
  await ana.button('Enregistrer').waitFor();
  await ana.text('Rubis').waitFor();
  // La note reprenait le clavier pendant que celui du choix se fermait, et la page restait vide
  await page.waitForTimeout(1000);
  assert.equal(await typing(), 0);
  await look();
  // Dans la liste
  await ana.open('/stones', 'Rechercher');
  await touch(ana.button('Rechercher'));
  await clear(/Nom de la pierre/);
  await page.keyboard.type('ru');
  await page.waitForTimeout(500);
  await look();
  await touch(ana.button('Rubis'));
  await touch(ana.button(/^Rubis, /));
  await page.waitForURL(/#\/stones\/ruby$/);
  assert.equal(await typing(), 0);
});

step('téléphone couché, chercher dans ses notes, le clavier ouvert', async (context) => {
  const upright = { width: 360, height: 640 };
  const lying = { width: 568, height: 290 };
  await turn(lying);
  await ana.open('/notes', 'Mes notes');
  // Deux, pour que cette étape se passe des autres : le champ n'est là qu'à partir de deux notes
  for (const text of ['Un matin gris', 'Un rêve bleu, posée sous l’oreiller']) {
    await touch(ana.button('Nouvelle note'));
    await ready('Ta note');
    await page.keyboard.type(text);
    await touch(ana.button('Enregistrer'));
    await ana.text(new RegExp(text)).waitFor();
  }
  const card = ana.text(/Un rêve bleu/);
  await page.waitForTimeout(1000);
  assert.equal(await typing(), 0);
  await place(ana.button('Retour'));
  await look();
  const label = /Un mot, ou une pierre/;
  await touch(field(label));
  await clear(label);
  await page.keyboard.type('reve bleu');
  await place(ana.text('1 note trouvée'));
  assert.equal(await typing(), keyboard());
  await page.waitForTimeout(400);
  await look();
  // À côté du champ, et non dessous, derrière le clavier
  const [box, typed] = [await card.boundingBox(), await field(label).boundingBox()];
  const shown = Math.min(box.y + box.height, screen.height - keyboard()) - Math.max(box.y, 0);
  context.diagnostic(`note trouvée : ${Math.round(shown)} px visibles sur ${screen.height - keyboard()}`);
  assert.ok(box.x >= typed.x + typed.width, `note à ${box.x}, champ jusqu'à ${typed.x + typed.width}`);
  assert.ok(shown > 40, `${shown} px de la note`);
  // Redressé puis recouché, le champ garde son texte et le clavier
  await turn(upright);
  await ready(label);
  await ana.holds(label, 'reve bleu');
  await look();
  await turn(lying);
  await ready(label);
  await page.keyboard.type(' introuvable');
  await place(ana.text('Aucune note trouvée.'));
  await look();
  await touch(ana.button('Effacer la recherche'));
  await ana.text('Aucune note trouvée.').waitFor({ state: 'detached' });
  await swipeTo(field(label));
  await touch(field(label));
  await clear(label);
  await page.keyboard.type('oreiller');
  await place(ana.text('1 note trouvée'));
  // Le doigt ouvre la note, là où elle dépasse du clavier
  const { x, y, width } = await card.boundingBox();
  await page.touchscreen.tap(x + width / 2, (y + screen.height - keyboard()) / 2);
  await ana.button('Enregistrer').waitFor();
  await page.waitForTimeout(1000);
  await look();
  await touch(ana.button('Fermer'));
  await ana.text('1 note trouvée').waitFor();
  await page.waitForTimeout(1000);
  assert.equal(await typing(), 0);
  await look();
});

step('téléphone couché, chercher plus loin les ressentis d’une tendance', async (context) => {
  // En dernier : les tendances des autres pierres sont remplacées
  await manyFeelings('/stones/quartz');
  const upright = screen;
  // Le plus petit iPhone
  await turn({ width: 568, height: 320 });
  await ana.open('/stones/quartz', 'Touche une tendance pour lire ceux qui en parlent.');
  const trend = page.getByRole('switch', { name: /^Sommeil/ });
  await swipeTo(trend, { top: 60 });
  await touch(trend);
  // La réponse vient d'elle-même à l'écran, avec le bouton qu'elle dit de toucher
  await place(ana.text(/Aucun ressenti montré ici/));
  const more = ana.button('En voir d’autres');
  await place(more);
  await look();
  await turn({ width: 740, height: 360 });
  await swipeTo(more, { top: 60 });
  await touch(more);
  await ana.text('2 ressentis sur 32 parlent de « Sommeil »').waitFor();
  // Les nouveaux prennent la place du bouton, sous le doigt
  await place(ana.text(/Texte 20\./));
  await look();
  const reads = await ana.cost(() => turn(upright));
  await ana.text(/Texte 20\./).waitFor();
  await look();
  assert.equal(reads, 0, 'tourner le téléphone ne relit rien');
  assert.deepEqual(ana.errors, []);
});
