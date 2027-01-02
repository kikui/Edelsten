// Les corrections en ligne, de bout en bout, et les lectures d'une pierre très commentée. Voir essai.ressentis.js.
import assert from 'node:assert/strict';
import { mkdirSync } from 'node:fs';
import { database, eraseAll, list, scenario, together } from './navigateur.js';

const quartz = '/stones/quartz';

/** CAPTURES=dossier : des images à regarder. */
async function capture(person, name) {
  if (!process.env.CAPTURES) return;
  mkdirSync(process.env.CAPTURES, { recursive: true });
  await person.page.screenshot({ path: `${process.env.CAPTURES}/${name}.png` });
}
const step = scenario('ana', 'bob', 'cleo', 'dan');

step('corriger, et approuver en même temps', async (context, ana, bob, cleo, dan) => {
  await together([ana, bob, cleo, dan], (person) => person.open(quartz, /Personne n’a encore/));
  await ana.tab('Résumé');
  await ana.button('Proposer une correction').click();
  await ana.page.getByRole('radio', { name: 'Dureté' }).or(ana.page.getByRole('checkbox', { name: 'Dureté' })).click();
  await ana.type(/Ce qu’il faudrait lire/, '7,1');
  await ana.type(/Source/, 'https://fr.wikipedia.org/wiki/Quartz');
  await ana.type('Pseudo', ana.name);
  await ana.button('Publier').click();
  await ana.text(/Encore 3 approbations/).waitFor();

  const others = [bob, cleo, dan];
  const opened = await together(others, (person) => person.cost(async () => {
    await person.tab('Résumé');
    await person.button(/J’approuve/).waitFor();
  }));
  assert.deepEqual(opened, [1, 1, 1], 'onglet Résumé : une correction, sans compte donc sans avis à lire');
  const approvals = async () => (await list(`${quartz}/corrections`))[0].approvals;
  const costs = await together(others, (person) => person.cost(async () => {
    await person.button(/J’approuve/).click();
    await person.page.getByRole('switch', { name: /Dureté/, checked: true }).waitFor();
    // L'écran la compte tout de suite, la base après d'éventuels nouveaux essais, de plus en plus espacés
    for (let left = 20; left && (await approvals()) !== '3'; left--) await person.page.waitForTimeout(500);
  }));
  context.diagnostic(`approuver : ${costs.join(', ')} lectures`);
  assert.equal(await approvals(), '3');
  await bob.open(quartz, /Personne n’a encore/);
  await bob.tab('Résumé');
  await bob.text(/Selon la communauté \(3 approbations\)/).waitFor();
});

step('un autre nom, cherché une fois approuvé', async (context, ana, bob, cleo, dan) => {
  const name = 'Galet inventé';
  await ana.open(quartz, /Personne n’a encore/);
  await ana.tab('Résumé');
  await ana.button('Proposer une correction').click();
  await ana.choice('Autre nom').click();
  await ana.type(/L’autre nom/, name);
  await ana.type(/Source/, 'https://fr.wikipedia.org/wiki/Quartz');
  await ana.type('Pseudo', ana.name);
  await ana.button('Publier').click();
  await ana.text(/Encore 3 approbations/).waitFor();
  await capture(ana, 'nom-propose');

  const approvals = async () => (await list(`${quartz}/corrections`)).find((one) => one.field === 'otherNames').approvals;
  // L'un après l'autre : chacun voit le compte du précédent
  for (const [count, person] of [bob, cleo, dan].entries()) {
    await person.open(quartz, /Personne n’a encore/);
    await person.tab('Résumé');
    await person.button(`J’approuve (${count})`).click();
    for (let left = 20; left && (await approvals()) !== `${count + 1}`; left--) await person.page.waitForTimeout(500);
    assert.equal(await approvals(), `${count + 1}`);
  }
  await dan.open(quartz, /Personne n’a encore/);
  await dan.tab('Résumé');
  await dan.text(new RegExp(name)).waitFor();
  await capture(dan, 'nom-approuve');

  await dan.open('/stones', 'Rechercher');
  const cost = await dan.cost(async () => {
    await dan.button('Rechercher').click();
    await dan.focused(/Nom de la pierre/);
    await dan.typeSurely(/Nom de la pierre/, 'galet invente');
    await dan.text(new RegExp(name)).waitFor();
  });
  await capture(dan, 'nom-cherche');
  assert.equal(cost, 1, 'chercher : le seul nom approuvé');
});

step('une pierre très commentée garde son plafond de lectures', async (context, ana, bob, cleo, dan) => {
  const text = (value) => ({ stringValue: value });
  const number = (value) => ({ integerValue: value });
  const item = (path, i, fields) => ({
    update: {
      name: `projects/demo-edelsten/databases/(default)/documents/stones/ruby/${path}/essai${i}`,
      fields: {
        author: text('Essai'), reports: number(0), hidden: { booleanValue: false },
        date: { timestampValue: new Date(Date.UTC(2026, 0, 1, 0, i)).toISOString() }, ...fields,
      },
    },
  });
  await database(':commit', {
    method: 'POST',
    body: {
      writes: Array.from({ length: 40 }, (_, i) => [
        item('feelings', i, { words: { arrayValue: { values: [text('calme')] } }, text: text(`Rubis ${i}`), votes: number(40 - i) }),
        item('corrections', i, {
          field: text('hardness'), value: text(`9,${i}`), source: text('https://fr.wikipedia.org/wiki/Rubis'), approvals: number(i % 3),
        }),
      ]).flat(),
    },
  });
  const sheet = await dan.cost(() => dan.open('/stones/ruby', /Rubis 0/));
  const overview = await dan.cost(async () => {
    await dan.tab('Résumé');
    await dan.text(/Encore 1 approbation /).waitFor();
  });
  const home = await dan.cost(async () => {
    await dan.open('/', /Pas encore de tendance/);
    // Ce qui suit les derniers ressentis ne se lit qu'une fois eux arrivés
    await dan.text('Les derniers ressentis').waitFor();
    await dan.scroll();
    await dan.text('À approuver').waitFor();
  });
  context.diagnostic(`fiche : ${sheet}, onglet Résumé : ${overview}, accueil : ${home} lectures`);
  assert.ok(sheet <= 33, `fiche : ${sheet}`);
  assert.ok(overview <= 31, `résumé : ${overview}`);
  // Jusqu'à 33 : tendances, 6 ressentis et 10 propositions, et ce que j'en ai dit sur chaque pierre. Ici, une seule pierre
  assert.ok(home <= 19, `accueil : ${home}`);

  // Les plus anciennes : la page suivante seulement, mon avis sur cette pierre étant déjà lu
  const show = async (button) => {
    await dan.scrollTo(button);
    await button.click();
  };
  await show(dan.button(/Voir les 7 autres$/));
  for (const next of [29, 19]) {
    const older = await dan.cost(async () => {
      await show(dan.button('Voir les plus anciennes'));
      await dan.text(new RegExp(`9,${next}(?!\\d)`)).waitFor();
    });
    context.diagnostic(`les plus anciennes, à partir de la ${next}e : ${older} lectures`);
    assert.equal(older, 10);
  }
});

step('tout effacer en même temps', async (context, ...everyone) => {
  const costs = await together(everyone, eraseAll);
  context.diagnostic(`« Mes ressentis » : ${costs.join(', ')} lectures`);
  assert.deepEqual(await list(`${quartz}/corrections`), []);
  for (const review of await list(`${quartz}/reviews`)) {
    assert.deepEqual([review.mine.fields ?? {}, review.approved.values ?? []], [{}, []]);
  }
});
