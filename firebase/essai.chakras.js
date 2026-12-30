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
    await dan.choice('Troisième œil').click();
    await dan.text(/1 pierre pour le chakra « Troisième œil »/).waitFor();
  });
  context.diagnostic(`recherche par chakra : ${cost} lectures`);
  // L'accueil, construit dessous, demande les mêmes tendances en même temps
  assert.equal(cost, 1);
  await dan.button(/Quartz.*Cité par 4 personnes/s).click();
  await dan.text(/Texte de ana/).waitFor();
});

step('trier la liste par ressentis ne lit que les tendances', async (context, ana, bob, cleo, dan) => {
  // Déjà lues il y a moins d'une minute, elles ne coûteraient rien : bob repart d'une page neuve
  // L'accueil, ouvert dessous, les demande aussi, parfois en même temps : une seule lecture pour les deux
  const first = await bob.cost(async () => {
    await bob.open('/stones', 'Chercher une pierre');
    await bob.button('Trier et filtrer').click();
    await bob.choice('Les plus ressenties').click();
    await bob.button(/^Voir \d+ pierres$/).click();
    await bob.button(/^Quartz,.*, 4 personnes$/s).waitFor();
    await look(bob, 'tri');
  });
  assert.equal(first, 1, 'lectures pour ouvrir et trier');
  // Par dureté, puis de nouveau par ressentis : déjà lues
  const again = await bob.cost(async () => {
    await bob.button('Trier et filtrer').click();
    for (const order of ['Les plus dures', 'Les plus ressenties']) await bob.choice(order).click();
    await bob.button(/^Voir \d+ pierres$/).click();
    await bob.button(/^Quartz,.*, 4 personnes$/s).waitFor();
  });
  assert.equal(again, 0);
  // La première de la liste, tout en haut
  const cards = await bob.page.getByRole('button', { name: /personne|ressenti$/ }).all();
  assert.match(await cards[0].getAttribute('aria-label') ?? await cards[0].innerText(), /^Quartz/);
  await bob.open(quartz, /Texte de bob/);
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

step('les favoris disent ce qui revient, sans lire plus que les tendances', async (context, ana, bob, cleo) => {
  const stones = [quartz, '/stones/ruby'];
  for (const stone of stones) {
    await together([ana, cleo], async (person) => {
      await person.open(stone, 'Dire mon ressenti');
      await write(person, ['Calme'], `Encore ${person.name}`, ['Cœur']);
    });
  }
  for (const stone of stones) {
    await bob.open(stone, /Encore ana/);
    await bob.page.getByRole('button', { name: 'Ajouter aux favoris' }).click();
    await bob.page.getByRole('button', { name: 'Retirer des favoris' }).waitFor();
  }
  // Page neuve : l'accueil, ouvert dessous, et la liste n'ont rien gardé
  const opened = await bob.cost(() => bob.open('/stones', 'Chercher une pierre'));
  const cost = await bob.cost(async () => {
    await bob.button('Favoris Onglet 3 sur 3').click();
    await bob.text('Ce qui revient dans tes favoris').waitFor();
    await bob.text('Calme · 2 pierres').waitFor();
    await bob.text('Cœur · 2 pierres').waitFor();
  });
  context.diagnostic(`liste : ${opened} lectures, puis favoris : ${cost}`);
  assert.ok(cost <= 1, `ouvrir les favoris : ${cost} lectures`);
  await look(bob, 'favoris');
  await bob.page.setViewportSize({ width: 390, height: 844 });
  await look(bob, 'favoris-telephone');
  await together([ana, cleo], eraseAll);
});
