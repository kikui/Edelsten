// Les ressentis en ligne, de bout en bout : quatre personnes, chacune dans son navigateur, sur le site compilé et les
// émulateurs, souvent en même temps. Les lectures comptées sont celles de l'offre gratuite : 50 000 par jour pour tous.
// Lancer : npm run essai (voir CLAUDE.md).
import assert from 'node:assert/strict';
import { database, eraseAll, list, scenario, together, trends, write } from './navigateur.js';

const quartz = '/stones/quartz';
const step = scenario('ana', 'bob', 'cleo', 'dan');

step('lire ne coûte presque rien tant que personne n’a écrit', async (context, ana, bob, cleo, dan) => {
  assert.equal(await ana.cost(() => ana.open('/', /Pas encore de tendance/)), 3, 'accueil : tendances, derniers ressentis, à approuver');
  const cost = await ana.cost(() => ana.open(quartz, /Personne n’a encore/));
  assert.ok(cost <= 3, `fiche vide, et l’accueil dessous : ${cost}`);
});

step('écrire, et voter en même temps que d’autres', async (context, ana, bob, cleo, dan) => {
  context.diagnostic(`écrire : ${await ana.cost(() => write(ana, ['Calme', 'Joie'], 'Une nuit tranquille'))} lectures`);
  await together([bob, cleo, dan], (person) => person.open(quartz, /Une nuit tranquille/));
  const costs = await together([bob, cleo, dan], (person) => person.cost(async () => {
    await person.button(/Pareil pour moi/).click();
    await person.text('Les plus partagés').waitFor();
  }));
  context.diagnostic(`voter : ${costs.join(', ')} lectures`);
  assert.deepEqual((await list(`${quartz}/feelings`)).map((one) => one.votes), ['3']);
  assert.deepEqual(await trends(), { people: 4, calme: 4, joie: 4 });
});

step('voter depuis l’accueil, pour un des derniers ressentis', async (context, ana, bob, cleo, dan) => {
  const cost = await bob.cost(() => bob.open('/', /Une nuit tranquille/));
  assert.ok(cost <= 4, `tendances, un ressenti, ma voix, à approuver : ${cost}`);
  await bob.text('Les derniers ressentis').waitFor();
  const votes = async () => (await list(`${quartz}/feelings`))[0].votes;
  const toggle = async (checked, count) => {
    await bob.button(/Pareil pour moi/).click();
    await bob.page.getByRole('switch', { name: /Une nuit tranquille/, checked }).waitFor();
    for (let left = 20; left && (await votes()) !== count; left--) await bob.page.waitForTimeout(500);
    assert.equal(await votes(), count);
  };
  await toggle(false, '2');
  assert.deepEqual(await trends(), { people: 3, calme: 3, joie: 3 });
  await toggle(true, '3');
  assert.deepEqual(await trends(), { people: 4, calme: 4, joie: 4 });
  await bob.open(quartz, /Une nuit tranquille/);
});

step('écrire en même temps : chacun ne compte qu’une fois', async (context, ana, bob, cleo, dan) => {
  await together([bob, cleo, dan], (person) => write(person, ['Calme', 'Courage'], `Texte de ${person.name}`));
  assert.deepEqual(await trends(), { people: 4, calme: 4, joie: 4, courage: 3 });
  const cost = await ana.cost(() => ana.open(quartz, /Texte de dan/));
  assert.ok(cost <= 7, `quatre ressentis, ma voix, tendances, accueil dessous : ${cost}`);
});

step('voter pour un ressenti supprimé entre-temps', async (context, ana, bob, cleo, dan) => {
  await dan.button('Supprimer mon ressenti').click();
  await dan.button('Supprimer').click();
  await dan.button('Dire mon ressenti').waitFor();
  const card = ana.page.getByRole('switch', { name: /Texte de dan/ });
  await card.getByRole('button', { name: /Pareil pour moi/ }).click();
  await ana.text(/vient d’être supprimé/).waitFor();
  await card.waitFor({ state: 'detached' });
  assert.deepEqual(await trends(), { people: 4, calme: 4, joie: 4, courage: 2 });
});

step('trois signalements en même temps masquent un ressenti', async (context, ana, bob, cleo, dan) => {
  await together([bob, cleo, dan], (person) => person.open(quartz, /Une nuit tranquille/));
  await together([bob, cleo, dan], async (person) => {
    await person.page.getByRole('switch', { name: /Une nuit tranquille/ })
      .getByRole('button', { name: 'Signaler ce ressenti' }).click();
    await person.button('Signaler').click();
    await person.text(/Ressenti signalé/).waitFor();
  });
  const hidden = (await list(`${quartz}/feelings`)).filter((one) => one.hidden);
  assert.deepEqual(hidden.map((one) => [one.author, one.reports]), [['ana', '3']]);
  await ana.open(quartz, /Masqué après 3 signalements/);
});

step('tout effacer en même temps', async (context, ...everyone) => {
  const costs = await together(everyone.slice(0, 3), eraseAll);
  context.diagnostic(`« Mes ressentis » : ${costs.join(', ')} lectures`);
  assert.deepEqual(await list(`${quartz}/feelings`), []);
  // Dan n'a plus de ressenti, mais son vote compte jusqu'à ce qu'il le retire.
  assert.deepEqual(await trends(), { people: 1, calme: 1, joie: 1 });
  await eraseAll(everyone[3]);
  assert.deepEqual(await trends(), { people: 0 });
});

step('plus de 30 ressentis : la suite à la demande, 10 lectures par appui', async (context, ana) => {
  // 45 ressentis, du moins voté et dernier écrit (0) au plus voté : la fiche montre d'abord 30, de 25 à 44 et de 0 à 9
  await together([...Array(45).keys()], (i) => {
    const words = i === 12 || i === 20 ? 'sommeil' : 'calme';
    return database(`${quartz}/feelings/essai${String(i).padStart(15, '0')}`, {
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
  const count = (value) => ({ integerValue: String(value) });
  await database('/trends/all', {
    method: 'PATCH',
    body: {
      fields: {
        stone: { stringValue: 'quartz' },
        stones: { mapValue: { fields: { quartz: { mapValue: { fields: {
          people: count(60), words: { mapValue: { fields: { calme: count(50), sommeil: count(10), coeur: count(5) } } },
        } } } } } },
      },
    },
  });
  await ana.open(quartz, 'Touche une tendance pour lire ceux qui en parlent.');
  const more = ana.button('En voir d’autres');
  const trend = (name) => ana.page.getByRole('switch', { name });
  // CAPTURES=dossier : des images à regarder
  const look = (name) => process.env.CAPTURES && ana.page.screenshot({ path: `${process.env.CAPTURES}/suite-${name}.png` });
  const costs = [await ana.cost(async () => {
    await trend(/^Sommeil/).click();
    await ana.text(/Aucun ressenti montré ici/).waitFor();
  })];
  await look('avant');
  costs.push(await ana.cost(async () => {
    await more.click();
    await ana.text('2 ressentis sur 32 parlent de « Sommeil »').waitFor();
    await ana.text('Il n’y en a pas d’autres.').waitFor();
  }));
  await look('apres');
  await trend(/^Cœur/).click();
  costs.push(await ana.cost(async () => {
    await more.click();
    await ana.text('1 ressenti sur 33 parle du chakra « Cœur »').waitFor();
  }));
  await ana.button('Tout montrer').click();
  // Des 15 restants, 12 sont encore à lire
  for (const text of [/Texte 24\./, /Texte 11\./]) {
    await ana.scrollTo(more);
    costs.push(await ana.cost(() => more.click()));
    // À la place du bouton, qui descend
    await ana.scrollTo(ana.text(text));
  }
  context.diagnostic(`toucher, sommeil, cœur, suite, suite : ${costs.join(', ')} lectures`);
  // Une demande sans réponse compte aussi une lecture
  assert.equal(costs[0], 0);
  assert.ok(costs.slice(1).every((cost) => cost >= 1 && cost <= 11), costs.join(', '));
});
