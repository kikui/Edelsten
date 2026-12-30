// Les chakras cités dans les ressentis en ligne, de bout en bout. Voir essai.ressentis.js.
import assert from 'node:assert/strict';
import { mkdirSync } from 'node:fs';
import { eraseAll, scenario, together, trends, write } from './navigateur.js';

const quartz = '/stones/quartz';
const step = scenario('ana', 'bob', 'cleo', 'dan');
/** CAPTURES=dossier : des images à regarder. */
const look = async (person, name) => {
  if (!process.env.CAPTURES) return;
  mkdirSync(process.env.CAPTURES, { recursive: true });
  await person.page.waitForTimeout(1500);
  await person.page.screenshot({ path: `${process.env.CAPTURES}/tendance-${name}.png` });
};

step('citer des chakras en même temps', async (context, ...everyone) => {
  const [ana, bob, cleo, dan] = everyone;
  await together(everyone, (person) => person.open(quartz, /Personne n’a encore/));
  await together([ana, bob, cleo], (person) => write(person, ['Calme'], `Texte de ${person.name}`, {
    ana: ['Cœur', 'Troisième œil'], bob: ['Cœur'], cleo: [],
  }[person.name]));
  assert.deepEqual(await trends(), { people: 3, calme: 3, coeur: 2, oeil: 1 });
  await ana.text('Chakras : Cœur, Troisième œil').waitFor();
  await dan.open(quartz, /Texte de ana/);
  await dan.text('Chakra : Cœur').waitFor();
  await dan.text('Chakras les plus cités').waitFor();
  // Le troisième œil, cité une seule fois, n'est pas une tendance
  await dan.text(/^Cœur \(2 personnes\)$/).waitFor();
});

step('« pareil pour moi » compte aussi pour les chakras, une fois par personne', async (context, ana, bob, cleo, dan) => {
  const vote = async (person, author) => {
    await person.page.getByRole('switch', { name: new RegExp(`Texte de ${author}`) })
      .getByRole('button', { name: /Pareil pour moi/ }).click();
  };
  await together([bob, cleo], (person) => person.open(quartz, /Texte de ana/));
  await together([bob, cleo, dan], (person) => vote(person, 'ana'));
  await dan.text(/^Troisième œil \(\d personnes\)$/).waitFor();
  // La base suit l'écran d'un peu, davantage quand plusieurs votent ensemble
  for (let left = 30; left && (await trends()).oeil !== 4; left--) await dan.page.waitForTimeout(500);
  assert.deepEqual(await trends(), { people: 4, calme: 4, coeur: 4, oeil: 4 });
});

step('toucher une tendance ne laisse que ce qui en parle, sans rien lire', async (context, ana, bob, cleo, dan) => {
  const trend = (name, checked) => dan.page.getByRole('switch', { name, checked });
  const cost = await dan.cost(async () => {
    await trend(/^Troisième œil/, false).click();
    await dan.text('1 ressenti sur 3 parle du chakra « Troisième œil »').waitFor();
    await trend(/^Troisième œil/, true).waitFor();
    await dan.text(/Texte de bob/).waitFor({ state: 'detached' });
    await look(dan, 'chakra');
    await trend(/^Calme/, false).click();
    await dan.text('3 ressentis sur 3 parlent de « Calme »').waitFor();
    await trend(/^Troisième œil/, false).waitFor();
    await look(dan, 'mot');
    await dan.button('Tout montrer').click();
    await dan.button('Tout montrer').waitFor({ state: 'detached' });
  });
  assert.equal(cost, 0);
});

step('chercher une pierre par chakra', async (context, ana, bob, cleo, dan) => {
  const cost = await dan.cost(async () => {
    await dan.open('/feelings', 'Ou sur quel chakra agir ?');
    await dan.page.getByRole('checkbox', { name: 'Troisième œil' })
      .or(dan.page.getByRole('radio', { name: 'Troisième œil' })).or(dan.button('Troisième œil')).first().click();
    await dan.text(/1 pierre pour le chakra « Troisième œil »/).waitFor();
  });
  context.diagnostic(`recherche par chakra : ${cost} lectures`);
  await dan.button(/Quartz.*Cité par 4 personnes/s).click();
  await dan.text(/Texte de ana/).waitFor();
});

step('supprimer son ressenti retire aussi ses chakras, tout effacer en même temps', async (context, ...everyone) => {
  const [, bob] = everyone;
  await bob.button('Supprimer mon ressenti').click();
  await bob.button('Supprimer').click();
  await bob.button('Dire mon ressenti').waitFor();
  // Son vote pour ana cite encore les deux
  assert.deepEqual(await trends(), { people: 4, calme: 4, coeur: 4, oeil: 4 });
  await everyone[0].open('/my-feelings', 'Chakras : Cœur, Troisième œil');
  await together(everyone, eraseAll);
  assert.deepEqual(await trends(), { people: 0 });
});
