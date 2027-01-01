// La liste et les favoris sur un téléphone couché, puis redressé : des cartes entières, et la même pierre en haut.
// Lancer : npm run essai-couche, avec NAVIGATEUR=firefox ou webkit devant (voir docs/essais.md).
import assert from 'node:assert/strict';
import { mkdirSync, readFileSync } from 'node:fs';
import { engine, scenario, visit } from './navigateur.js';

const scene = scenario('bob');
const lying = { width: 740, height: 360 };
const upright = { width: 360, height: 740 };
/** CAPTURES=dossier : une image de chaque moment. */
const shots = process.env.CAPTURES;
const stones = JSON.parse(readFileSync('../assets/data/stones.json', 'utf8')).slice(0, 30);

let ana;
let page;

const step = (name, run) => scene(name, async (context, bob) => {
  try {
    await run(context, bob);
  } catch (error) {
    if (ana) context.diagnostic(await ana.report());
    await look('echec').catch(() => {});
    throw error;
  }
});

async function look(name) {
  if (!shots) return;
  mkdirSync(shots, { recursive: true });
  await page.waitForTimeout(500);
  await page.screenshot({ path: `${shots}/couche-${engine}-${name}.png` });
}

/** L'onglet du bas. */
const favorites = () => page.getByRole('button', { name: /^Favoris Onglet/ });

/** Les cartes à l'écran, même en partie, entre la recherche et les onglets du bas. */
async function cards() {
  const top = await page.getByRole('button', { name: 'Trier et filtrer' }).first().boundingBox();
  const bottom = await favorites().boundingBox();
  const area = { top: top.y + top.height, bottom: bottom.y };
  const found = [];
  for (const { title } of stones) {
    const card = page.getByRole('button', { name: new RegExp(`^${title}, `) });
    const box = await card.count() ? await card.first().boundingBox({ timeout: 5000 }).catch(() => null) : null;
    if (box && box.y + box.height > area.top + 8 && box.y < area.bottom) found.push({ title, ...box });
  }
  found.sort((a, b) => a.y - b.y || a.x - b.x);
  // Une carte coupée par le bord n'est donnée que pour ce qui s'en voit : moins haute que les autres
  const full = Math.max(...found.map(({ height }) => height));
  return { found, whole: found.filter(({ height }) => height > full - 1) };
}

async function turn(size) {
  await page.setViewportSize(size);
  await page.waitForTimeout(1500);
}

async function wheel(distance) {
  const { width, height } = page.viewportSize();
  await page.mouse.move(width / 2, height / 2);
  await page.mouse.wheel(0, distance);
  await page.waitForTimeout(1000);
}

/** Des cartes entières, plusieurs par ligne ; puis plus bas, redressé et recouché, la même pierre. */
async function check(context, name) {
  const first = await cards();
  context.diagnostic(`${name} : ${first.whole.length} pierres entières, de ${Math.round(first.found[0].height)} px de haut`);
  await look(`${name}-1`);
  assert.ok(first.whole.length >= 3, `${first.whole.length} pierres entières`);
  // Toutes celles de la première ligne, dès l'ouverture
  assert.deepEqual(first.whole.slice(0, 3), first.found.slice(0, 3));

  await wheel(600);
  await look(`${name}-2`);
  const { found } = await cards();
  assert.notEqual(found[0].title, first.found[0].title, 'la molette défile');
  for (const [size, at] of [[upright, 3], [lying, 4]]) {
    await turn(size);
    await look(`${name}-${at}`);
    const now = (await cards()).found.map(({ title }) => title);
    assert.ok(now.includes(found[0].title), `${found[0].title} : parmi ${now}`);
  }
}

step('la liste, téléphone couché', async (context, bob) => {
  ana = await visit(bob.page.context().browser(), 'ana', { viewport: lying, hasTouch: true });
  page = ana.page;
  await page.addInitScript((ids) => {
    // La page vide d'avant l'appli n'a pas de stockage
    if (location.protocol === 'http:') localStorage.setItem('favorites', JSON.stringify(ids));
  }, stones.map(({ id }) => id));
  await ana.open('/stones', stones[0].title);
  await check(context, 'liste');
});

step('les favoris : les mêmes cartes, et le résumé dessous', async (context) => {
  const { height } = (await cards()).found[0];
  await favorites().click();
  await page.waitForTimeout(1500);
  await check(context, 'favoris');
  assert.equal((await cards()).found[0].height, height);
  await ana.scrollTo(ana.text('Ce qui revient dans tes favoris'));
  await wheel(1000);
  await look('favoris-5');
  assert.deepEqual(ana.errors, []);
});
