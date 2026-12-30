// Les pierres demandées en ligne, de bout en bout, et le plafond de lectures de leur écran. Voir essai.ressentis.js.
import assert from 'node:assert/strict';
import { database, eraseAll, list, scenario, together } from './navigateur.js';

const step = scenario('ana', 'bob', 'cleo', 'dan');
const field = 'Nom de la pierre';
const open = (person) => person.open('/requests', /Une pierre manque au grimoire/);
// L'émulateur en rend 20 par page sans le demander
const requests = () => list('/requests?pageSize=100');

step('la même pierre, demandée à quatre au même moment, ne fait qu’une demande', async (context, ...everyone) => {
  await together(everyone, open);
  // Inventé : une vraie pierre finirait par entrer au catalogue, et ne se demanderait plus
  const spellings = ['Œuf de dragon', 'œuf-de-dragon', 'ŒUF DE DRAGON', 'oeuf de dragon'];
  await together(everyone, (person) => person.type(field, spellings[everyone.indexOf(person)]));
  await together(everyone, (person) => person.button('Demander cette pierre').click());
  await together(everyone, (person) => person.text(/est demandée, merci/).waitFor());
  const all = await requests();
  assert.deepEqual(all.map(({ supports, hidden }) => [supports, hidden]), [['4', false]]);
  // Retenue sur l'appareil : l'accueil pourra dire « Tu l'avais demandée » sans rien lire
  for (const { page } of everyone) {
    assert.deepEqual(await page.evaluate(() => JSON.parse(localStorage.getItem('askedStones'))), ['oeuf-de-dragon']);
  }
});

step('retirer son soutien, puis le redonner', async (context, ana) => {
  await open(ana);
  const mine = (checked) => ana.page.getByRole('switch', { checked }).first();
  await mine(true).getByRole('button').or(ana.button(/Je la veux aussi/)).first().click();
  await mine(false).waitFor();
  for (let left = 20; left && (await requests())[0].supports !== '3'; left--) await ana.page.waitForTimeout(500);
  assert.equal((await requests())[0].supports, '3');
  await ana.button(/Je la veux aussi/).first().click();
  await mine(true).waitFor();
  for (let left = 20; left && (await requests())[0].supports !== '4'; left--) await ana.page.waitForTimeout(500);
  assert.equal((await requests())[0].supports, '4');
});

step('signalée par trois personnes, plus personne ne la voit', async (context, ana, bob, cleo, dan) => {
  await ana.type(field, 'Pas une pierre');
  await ana.button('Demander cette pierre').click();
  await ana.text(/est demandée, merci/).waitFor();
  const others = [bob, cleo, dan];
  await together(others, open);
  await together(others, async (person) => {
    await person.button('Signaler cette demande : Pas une pierre').click();
    await person.button('Signaler').click();
    await person.text('Demande signalée, merci.').waitFor();
  });
  assert.equal((await requests()).find(({ name }) => name === 'Pas une pierre').hidden, true);
  await bob.type(field, 'pas une pierre');
  await bob.button('Demander cette pierre').click();
  await bob.text(/est masquée/).waitFor();
  await open(ana);
  await ana.text(/Masquée après 3 signalements/).waitFor();
});

step('avec beaucoup de demandes, l’écran garde son plafond de lectures', async (context, ana) => {
  const number = (value) => ({ integerValue: value });
  await database(':commit', {
    method: 'POST',
    body: {
      writes: Array.from({ length: 40 }, (_, i) => ({
        update: {
          name: `projects/demo-edelsten/databases/(default)/documents/requests/essai-${i}`,
          fields: {
            name: { stringValue: `Essai ${i}` }, supports: number(100 - i), reports: number(0), hidden: { booleanValue: false },
            date: { timestampValue: new Date(Date.UTC(2026, 0, 1, 0, i)).toISOString() },
          },
        },
      })),
    },
  });
  // Depuis l'accueil, qui lit les tendances : ouvert par son adresse, l'écran l'a dessous et compte 1 de plus
  const home = await ana.cost(() => ana.open('/', /Pas encore de tendance/));
  const cost = await ana.cost(async () => {
    await ana.button('Demander une pierre absente').click();
    await ana.text('Essai 0').waitFor();
  });
  context.diagnostic(`accueil : ${home} lectures`);
  context.diagnostic(`demandes : ${cost} lectures`);
  // 20 demandes, mes soutiens, et mes deux demandes que la liste n'a pas
  assert.ok(cost <= 23, `demandes : ${cost}`);
});

step('tout effacer en même temps', async (context, ...everyone) => {
  const costs = await together(everyone, eraseAll);
  context.diagnostic(`« Mes ressentis » : ${costs.join(', ')} lectures`);
  const left = (await requests()).filter(({ name }) => !name.startsWith('Essai'));
  // Masquée, elle reste pour ne pas être republiée
  assert.deepEqual(left.map(({ name, supports }) => [name, supports]), [['Pas une pierre', '0']]);
  for (const supporter of await list('/supporters')) assert.deepEqual(supporter.supported.values ?? [], []);
  for (const { page } of everyone) {
    assert.deepEqual(await page.evaluate(() => JSON.parse(localStorage.getItem('askedStones'))), []);
  }
});
