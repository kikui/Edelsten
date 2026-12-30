// Les photos de Wikimedia Commons proposées en ligne, de bout en bout, avec le vrai Commons : c'est lui qui dit l'auteur et la
// licence, et qui sert l'image. Voir essai.ressentis.js.
import assert from 'node:assert/strict';
import { eraseAll, list, scenario, together } from './navigateur.js';

const quartz = '/stones/quartz';
const tibet = 'https://commons.wikimedia.org/wiki/File:Quartz%2C_Tibet.jpg';
const step = scenario('ana', 'bob', 'cleo', 'dan');

const openPhotos = async (person) => {
  await person.open(quartz, /Personne n’a encore/);
  await person.tab('Photos');
  await person.button('Proposer une photo').waitFor();
};
/** Les images que Commons a vraiment envoyées à cette personne. */
const received = new Map();
const watch = (person) => {
  received.set(person, []);
  person.page.on('response', (response) => {
    if (new URL(response.url()).hostname === 'thumb.wikimedia.org') received.get(person).push(response.status());
  });
};
const search = async (person, link) => {
  await person.type('Le lien de la photo', link);
  await person.button('Chercher la photo').click();
};
/** L'appli montre un avis tout de suite, la base l'a un peu après. */
const until = async (person, read, expected) => {
  for (let left = 30; left && (await read()) !== expected; left--) await person.page.waitForTimeout(500);
  assert.equal(await read(), expected);
};

step('proposer une photo, son auteur et sa licence lus sur Commons', async (context, ...everyone) => {
  const [ana] = everyone;
  everyone.forEach(watch);
  // Ce qui dépasse de l'écran n'existe pas pour un lecteur d'écran, et une photo prend de la place
  await together(everyone, (person) => person.page.setViewportSize({ width: 400, height: 2400 }));
  await together(everyone, openPhotos);
  await ana.button('Proposer une photo').click();
  await ana.type('Le lien de la photo', 'https://example.org/quartz.jpg');
  await ana.text(/Pas le lien d’une photo/).waitFor();
  await search(ana, 'https://commons.wikimedia.org/wiki/File:Quartz_Br%C3%A9sil.jpg');
  await ana.text(/déjà sur la fiche/).waitFor();
  await search(ana, 'https://commons.wikimedia.org/wiki/File:Edelsten_photo_qui_n_existe_pas.jpg');
  await ana.text(/n’existe pas sur Commons/).waitFor();
  assert.deepEqual(received.get(ana), []);
  // Le lien d'une photo ouverte dans un article de Wikipédia, tel que le navigateur le donne
  await search(ana, 'https://fr.wikipedia.org/wiki/Quartz#/media/Fichier:Quartz,_Tibet.jpg');
  await ana.text(/JJ Harrison, CC BY-SA 2\.5/).waitFor();
  await ana.type('Pseudo', ana.name);
  await ana.button('Publier').click();
  await ana.text(/Encore 3 approbations/).waitFor();
  const [{ field, value, source, license }] = await list(`${quartz}/corrections`);
  assert.deepEqual({ field, value, source, license }, { field: 'picture', value: 'JJ Harrison', source: tibet, license: 'CC BY-SA 2.5' });
  assert.ok(received.get(ana).length && received.get(ana).every((status) => status === 200), `Commons : ${received.get(ana)}`);
  assert.equal(await ana.page.getByText('Photo injoignable.').count(), 0);
  // Une par personne
  assert.ok(await ana.button('Proposer une photo').isDisabled());
});

step('regarder la photo d’un autre, puis approuver en même temps', async (context, ana, bob, cleo, dan) => {
  const others = [bob, cleo, dan];
  const costs = await together(others, (person) => person.cost(async () => {
    await openPhotos(person);
    await person.button(/J’approuve/).waitFor();
  }));
  context.diagnostic(`fiche et onglet Photos : ${costs.join(', ')} lectures`);
  // Une image que personne n'a encore approuvée ne se charge pas seule
  assert.deepEqual(others.map((person) => received.get(person)), [[], [], []]);
  await together(others, async (person) => {
    await person.button(/Voir la photo/).click();
    await person.page.getByRole('img', { name: 'Photo : Quartz' }).nth(1).waitFor();
  });
  await until(bob, async () => others.every((person) => received.get(person).includes(200)), true);
  await together(others, async (person) => {
    await person.button(/J’approuve/).click();
    await person.page.getByRole('switch', { checked: true }).waitFor();
  });
  await until(bob, async () => (await list(`${quartz}/corrections`))[0].approvals, '3');
});

step('approuvée, elle se montre à tous, et ne se propose plus', async (context, ana, bob) => {
  await together([ana, bob], async (person) => {
    await openPhotos(person);
    await person.text(/Selon la communauté \(3 approbations\)/).waitFor();
  });
  await bob.button('Proposer une photo').click();
  await search(bob, tibet);
  await bob.text(/déjà sur la fiche/).waitFor();
  // Dans sa proposition, ana ne la revoit pas une seconde fois
  assert.equal(await ana.page.getByRole('img', { name: 'Photo : Quartz' }).count(), 2);
});

step('approuver depuis l’accueil, et signaler à trois', async (context, ana, bob, cleo, dan) => {
  await search(bob, 'https://commons.wikimedia.org/wiki/File:Quartz-46809.jpg');
  await bob.button('Publier').waitFor();
  await bob.type('Pseudo', bob.name);
  await bob.button('Publier').click();
  await bob.text(/Encore 3 approbations/).waitFor();
  await cleo.open('/', /Pas encore de tendance/);
  await cleo.scroll();
  await cleo.text('À approuver').waitFor();
  await cleo.button(/J’approuve/).click();
  const second = async () => (await list(`${quartz}/corrections`)).find((one) => one.author === 'bob');
  await until(cleo, async () => (await second()).approvals, '1');

  const others = [ana, cleo, dan];
  await together(others, async (person) => {
    await openPhotos(person);
    await person.text(/^bob, le/).waitFor();
  });
  await together(others, async (person) => {
    // Celle d'ana, approuvée, vient après ; elle-même ne peut pas signaler la sienne
    await person.button('Signaler cette photo').first().click();
    await person.button('Signaler').click();
    await person.text(/Photo signalée/).waitFor();
  });
  assert.deepEqual([(await second()).reports, (await second()).hidden], ['3', true]);
  await openPhotos(bob);
  await bob.text(/Masquée après 3 signalements/).waitFor();
});

step('approuver une photo supprimée entre-temps', async (context, ana, bob, cleo, dan) => {
  await dan.button(/J’approuve/).click();
  await until(dan, async () => (await list(`${quartz}/corrections`)).find((one) => one.author === 'ana').approvals, '2');
  await ana.button('Supprimer ma photo').click();
  await ana.button('Supprimer').click();
  await ana.button('Supprimer ma photo').waitFor({ state: 'detached' });
  await dan.button(/J’approuve/).click();
  await dan.text(/vient d’être supprimée/).waitFor();
});

step('tout effacer en même temps', async (context, ana, bob, cleo) => {
  await together([bob, cleo], eraseAll);
  assert.deepEqual(await list(`${quartz}/corrections`), []);
});
