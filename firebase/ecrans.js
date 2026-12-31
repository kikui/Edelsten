// Photographie les principaux écrans au format téléphone et les réunit dans docs/apercu.jpg. Lancé par tool/ecrans.sh, sur
// build/web, sans émulateur : la communauté est celle d'exemple.
import assert from 'node:assert/strict';
import { mkdirSync, readFileSync } from 'node:fs';
import { readFile } from 'node:fs/promises';
import http from 'node:http';
import { extname, join, normalize } from 'node:path';
import { launch, site, visit } from './navigateur.js';

const phone = { width: 390, height: 844 };
/** Fixe, pour que la phrase du jour et les nouvelles pierres ne changent pas d'une fois à l'autre. */
const today = new Date('2026-12-31T12:00:00');
const favorites = ['amethyst', 'labradorite', 'ruby', 'malachite'];
const notes = [
  { stoneId: 'amethyst', updated: '2026-12-30T21:40:00', text: 'Posée sur la table de nuit depuis une semaine. Je m’endors plus vite, ou je crois que je m’endors plus vite.' },
  { stoneId: 'labradorite', updated: '2026-12-27T10:15:00', text: 'Ses reflets bleus ne se voient que sous un certain angle : la photographier près de la fenêtre, le matin.' },
  { updated: '2026-12-20T18:05:00', text: 'À la bourse aux minéraux : chercher une fluorite verte et demander d’où elle vient.' },
];

const stones = JSON.parse(readFileSync('../assets/data/stones.json', 'utf8'));

const types = {
  '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp',
};
const root = '../build/web';
const server = http.createServer(async (request, response) => {
  const path = normalize(decodeURIComponent(new URL(request.url, site).pathname));
  try {
    const file = await readFile(join(root, path === '/' ? 'index.html' : path));
    response.writeHead(200, { 'content-type': types[extname(path)] ?? (path === '/' ? 'text/html' : 'application/octet-stream') });
    response.end(file);
  } catch {
    response.writeHead(404).end();
  }
});
await new Promise((ready, failed) => server.once('error', failed).listen(new URL(site).port, '127.0.0.1', ready));

/** Chaque écran : son titre sur la planche, son adresse, ce qui dit qu'il est prêt, et les gestes d'avant la photo. */
const screens = [
  ['L’accueil et ses tendances', '/', 'Ouvrir le grimoire'],
  [`Le grimoire : ${stones.length} pierres`, '/stones', /Agate/],
  ['Les ressentis d’une pierre', '/stones/amethyst', 'Les plus partagés'],
  ['Sa fiche, chaque donnée sourcée', '/stones/amethyst', 'Les plus partagés', (person) => person.tab('Résumé')],
  ['Dire son ressenti', '/stones/amethyst', 'Les plus partagés', async (person) => {
    await person.button('Dire mon ressenti').click();
    for (const word of ['Calme', 'Sommeil']) await person.page.getByRole('checkbox', { name: word }).click();
  }],
  ['Chercher par ressenti', '/feelings', /Calme/, (person) => person.choice(/^Calme/).click()],
  ['Ses notes, sur l’appareil', '/notes', /Posée sur la table de nuit/],
  ['Ses pierres favorites', '/favorites-stones', /Labradorite/],
];

const browser = await launch();
try {
  const person = await visit(browser, 'ana', { viewport: phone, deviceScaleFactor: 2, serviceWorkers: 'block' });
  await person.page.clock.setFixedTime(today);
  await person.page.addInitScript(([liked, written]) => {
    // Pas sur la page vide d'avant, qui n'a pas de stockage
    if (location.protocol !== 'http:') return;
    localStorage.setItem('favorites', JSON.stringify(liked));
    localStorage.setItem('notes', JSON.stringify(JSON.stringify(written)));
    localStorage.setItem('installHidden', 'true');
  }, [favorites, notes.map((note, i) => ({ id: String(i + 1), ...note }))]);

  const shots = [];
  for (const [title, path, ready, prepare] of screens) {
    await person.open(path, ready);
    await prepare?.(person);
    // Le temps que les photos arrivent et que les animations finissent
    await person.page.waitForLoadState('networkidle');
    await person.page.waitForTimeout(1500);
    const image = await person.page.screenshot();
    shots.push({ title, image: image.toString('base64') });
    if (process.env.CAPTURES) {
      mkdirSync(process.env.CAPTURES, { recursive: true });
      await person.page.screenshot({ path: `${process.env.CAPTURES}/${shots.length}.png` });
    }
  }
  assert.deepEqual(person.errors, [], 'erreurs dans le navigateur');

  const page = await browser.newPage({ viewport: { width: 1880, height: 1000 } });
  // Couleurs de l'appli (GradientBackground, LogoWidget), comme tool/apercu.html
  await page.setContent(`<!DOCTYPE html><html lang="fr"><meta charset="UTF-8"><style>
    @font-face { font-family: Roboto; src: url(data:font/ttf;base64,${readFileSync(process.env.POLICE, 'base64')}); }
    body { margin: 0; padding: 48px 40px 36px; background: linear-gradient(to bottom left, #021534, #445269); color: #FFF; font-family: Roboto; text-align: center; }
    header { display: flex; align-items: center; justify-content: center; gap: 20px; font-size: 64px; color: #B8C8E3; }
    header img { height: 84px; }
    main { display: grid; grid-template-columns: repeat(4, 1fr); gap: 44px 40px; margin: 40px 0 32px; }
    figure { margin: 0; }
    figure img { display: block; width: 100%; box-sizing: border-box; border: 6px solid #0A0F1A; border-radius: 36px; }
    figcaption { margin-bottom: 16px; font-size: 26px; }
    footer { font-size: 20px; color: #B8C8E3; }
  </style><body>
    <header><img src="data:image/png;base64,${readFileSync('../assets/images/logo.png', 'base64')}" alt="">Edelsten</header>
    <main>${shots.map(({ title, image }) => `<figure><figcaption>${title}</figcaption><img src="data:image/png;base64,${image}" alt=""></figure>`).join('')}</main>
    <footer>Communauté d’exemple, inventée. Photos : Wikimedia Commons, auteur et licence de chacune dans assets/data/stones.json.</footer>
  </body></html>`);
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: '../docs/apercu.jpg', type: 'jpeg', quality: 85, fullPage: true });
} finally {
  await browser.close();
  server.close();
  server.closeAllConnections();
}
