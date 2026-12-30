// Une visite complète, de l'accueil à une note enregistrée, puis la communauté : derniers ressentis, pierres demandées,
// comparaison de deux pierres. Sert surtout à Firefox et à WebKit, le
// moteur de Safari : NAVIGATEUR=firefox ou webkit (npm run essai-navigateurs).
import assert from 'node:assert/strict';
import { mkdirSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { engine, eraseAll, list, scenario, site, write } from './navigateur.js';

// Ana visite ; Bob, dans un autre navigateur, ne fait qu'écrire ce qu'elle lit
const step = scenario('ana', 'bob');
/** CAPTURES=dossier : une image de chaque étape, à regarder. */
const shots = process.env.CAPTURES;
let count = 0;
const look = async (person) => {
  if (!shots) return;
  mkdirSync(shots, { recursive: true });
  // Le temps que les photos arrivent
  await person.page.waitForTimeout(2000);
  await person.page.screenshot({ path: `${shots}/${engine}-${++count}.png` });
};

step('l’accueil, puis la liste', async (context, ana) => {
  await ana.open('/', 'Ouvrir le grimoire');
  await look(ana);
  await ana.button('Ouvrir le grimoire').click();
  await ana.text(/Agate/).waitFor();
  await look(ana);
});

step('chercher une pierre, ouvrir sa fiche, la mettre en favori', async (context, ana) => {
  await ana.button('Rechercher').click();
  await ana.focused(/Nom de la pierre/);
  await ana.page.keyboard.type('rub');
  await ana.button('Rubis').click();
  await ana.button('Rubis, Le corindon rouge').click();
  await ana.page.waitForURL(/#\/stones\/ruby$/);
  await ana.tab('Résumé');
  await ana.text(/Al2O3/).waitFor();
  await look(ana);
  await ana.tab('Photos');
  await look(ana);
  await ana.page.getByRole('button', { name: 'Ajouter aux favoris' }).click();
  await ana.page.getByRole('button', { name: 'Retirer des favoris' }).waitFor();
});

step('toucher la famille ouvre ses pierres, à une adresse qui se recharge', async (context, ana) => {
  await ana.tab('Résumé');
  await ana.button(/Famille.*Oxydes/s).click();
  await ana.page.waitForURL(/#\/stones\?famille=Oxydes$/);
  await ana.button(/^Hématite,/).waitFor();
  await look(ana);
  await ana.page.reload();
  await ana.button(/^Hématite,/).waitFor();
  assert.equal(await ana.text(/^Agate,/).count(), 0);
  await ana.open('/stones/ruby', 'Partager');
});

step('partager une fiche copie son adresse', async (context, ana) => {
  // Sans écran, Chromium refuse d'office ce qu'il accorde en vrai
  if (engine === 'chromium') await ana.page.context().grantPermissions(['clipboard-write', 'clipboard-read']);
  await ana.button('Partager').click();
  await ana.text('Adresse de la fiche copiée.').waitFor();
  // Les autres moteurs ne laissent pas relire ce qui est copié
  if (engine === 'chromium') {
    assert.equal(await ana.page.evaluate(() => navigator.clipboard.readText()), `${site}/pierre/ruby.html`);
  }
});

step('le lien reçu ouvre la fiche, et Retour mène à la liste, pas à la petite page', async (context, ana) => {
  const friend = await ana.page.context().newPage();
  // La page peut partir vers la fiche avant d'avoir fini de se charger
  await friend.goto(`${site}/pierre/ruby.html`, { waitUntil: 'commit' });
  await friend.waitForURL(/\/#\/stones\/ruby$/);
  await friend.getByRole('button', { name: 'Partager' }).waitFor({ timeout: 60_000 });
  await friend.goBack();
  // L'appli a mis la liste sous la fiche
  await friend.waitForURL(/\/#\/stones$/);
  // L'ancienne forme, déjà partagée
  await friend.goto(`${site}/#/stones/ruby`);
  await friend.getByRole('button', { name: 'Partager' }).waitFor({ timeout: 60_000 });
  await friend.close();
});

step('revenir en arrière avec le navigateur', async (context, ana) => {
  await ana.page.goBack();
  await ana.button('Notes Onglet 2 sur 3').waitFor();
  await ana.button('Favoris Onglet 3 sur 3').click();
  await ana.button('Rubis, Le corindon rouge').waitFor();
  await look(ana);
});

const note = 'Été à l’île : 7,5 €';
step('écrire une note, la lier à une pierre, la retrouver en rechargeant', async (context, ana) => {
  await ana.open('/notes', /Aucune note pour l’instant/);
  await ana.button('Nouvelle note').click();
  // Le champ se choisit tout seul : taper sans y toucher
  await ana.focused('Ta note');
  await ana.page.keyboard.type(note);
  await ana.page.keyboard.press('Enter');
  await ana.page.keyboard.type('Deuxième ligne');
  await ana.button('Lier à une pierre').click();
  await ana.type('Nom de la pierre', 'quartz');
  await look(ana);
  await ana.page.getByRole('button', { name: /^Quartz/ }).first().click();
  await ana.text(/Quartz/).waitFor();
  await look(ana);
  await ana.button('Enregistrer').click();
  await ana.text(/Aucune note/).waitFor({ state: 'detached' });
  await ana.page.reload();
  await ana.text(/Été à l’île/).waitFor();
  await look(ana);
});

step('partager sa note la copie en entier, avec le nom de sa pierre', async (context, ana) => {
  if (engine === 'chromium') await ana.page.context().grantPermissions(['clipboard-write', 'clipboard-read']);
  await ana.button('Partager la note').click();
  await ana.text('Note copiée.').waitFor();
  if (engine === 'chromium') {
    const copied = await ana.page.evaluate(() => navigator.clipboard.readText());
    assert.match(copied, new RegExp(`^${note}\nDeuxième ligne\n\nPierre : Quartz`));
  }
  await look(ana);
});

step('sur un téléphone, partager sa note ouvre son menu, sans rien copier', async (context, ana) => {
  // Le menu lui-même n'existe pas ici : on ne voit que ce qui lui est donné
  const phone = await ana.page.context().browser().newContext({
    userAgent: 'Mozilla/5.0 (Linux; Android 16; Pixel 10) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Mobile Safari/537.36',
    viewport: { width: 400, height: 800 }, locale: 'fr-FR', serviceWorkers: 'block',
  });
  await phone.addInitScript(() => {
    window.shared = [];
    navigator.canShare = () => true;
    // Comme un vrai navigateur, qui refuse hors d'un appui
    navigator.share = async (data) => {
      if (navigator.userActivation && !navigator.userActivation.isActive) throw new DOMException('', 'NotAllowedError');
      window.shared.push(data);
    };
  });
  try {
    const page = await phone.newPage();
    const saved = await ana.page.evaluate(() => ({ ...localStorage }));
    await page.addInitScript((all) => Object.entries(all).forEach(([key, value]) => localStorage.setItem(key, value)), saved);
    await page.goto(`${site}/#/notes`);
    await page.getByRole('button', { name: 'Partager la note' }).click({ timeout: 60_000 });
    await page.waitForFunction(() => window.shared.length > 0);
    const shared = await page.evaluate(() => window.shared);
    assert.equal(shared.length, 1);
    assert.match(shared[0].text, new RegExp(`^${note}\\nDeuxième ligne\\n\\nPierre : Quartz`));
    assert.equal(shared[0].url, undefined);
    assert.equal(await page.getByText('Note copiée.').count(), 0);
    if (shots) await page.screenshot({ path: `${shots}/${engine}-telephone.png` });
  } finally {
    await phone.close();
  }
});

step('chercher dans ses notes, sans accent, par le texte puis par la pierre', async (context, ana) => {
  await ana.button('Nouvelle note').click();
  await ana.focused('Ta note');
  await ana.page.keyboard.type('Une autre');
  await ana.button('Enregistrer').click();
  const label = /Un mot, ou une pierre/;
  await ana.type(label, 'ile ete');
  await ana.text('1 note trouvée').waitFor();
  await ana.text(/Été à l’île/).waitFor();
  await look(ana);
  await ana.type(label, 'quartz');
  await ana.text('1 note trouvée').waitFor();
  await ana.type(label, 'introuvable');
  await ana.text('Aucune note trouvée.').waitFor();
  await look(ana);
  await ana.button('Effacer la recherche').click();
  await ana.text('Aucune note trouvée.').waitFor({ state: 'detached' });
  // La loupe a pris la place de la croix, et mène au champ. L'infobulle, ouverte sous la souris, répète son nom
  await ana.button(/^Rechercher/).click();
  await ana.focused(label);
  await ana.page.keyboard.type('autre');
  await ana.text('1 note trouvée').waitFor();
  // Une seule note pour la suite
  await ana.button('Supprimer la note').click();
  await ana.button('Supprimer').click();
  await ana.text('Aucune note trouvée.').waitFor();
});

step('sauver ses notes dans un fichier, les effacer, les reprendre', async (context, ana) => {
  await ana.open('/backup', 'Sauver dans un fichier');
  const download = ana.page.waitForEvent('download');
  await ana.button('Sauver dans un fichier').click();
  const file = await download;
  const path = `${tmpdir()}/${engine}-${file.suggestedFilename()}`;
  await file.saveAs(path);
  const saved = readFileSync(path, 'utf8');
  assert.match(saved, /Été à l’île : 7,5 €\\nDeuxième ligne/);

  await ana.page.evaluate(() => localStorage.clear());
  await ana.open('/backup', /Rien à sauver/);
  const chooser = ana.page.waitForEvent('filechooser');
  await ana.button('Reprendre un fichier').click();
  await (await chooser).setFiles(path);
  await ana.text(/Sur cet appareil : 1 note/).waitFor();
  await look(ana);
  await ana.open('/notes', /Été à l’île/);
});

/** Un téléphone ordinaire, où il faut défiler. */
const phone = { width: 390, height: 760 };
const computer = { width: 1366, height: 768 };

step('descendre jusqu’aux derniers ressentis, et y voter', async (context, ana, bob) => {
  for (const [stone, words, text, chakras] of [
    ['agate', ['Douceur'], 'Un galet de rivière', []],
    ['emerald', ['Joie'], 'Un jardin après la pluie', []],
    ['amethyst', ['Calme', 'Sommeil'], 'Le soir, près du lit', ['Couronne']],
    ['ruby', ['Calme', 'Courage'], 'Avant un entretien', ['Couronne', 'Racine']],
  ]) {
    await bob.open(`/stones/${stone}`, /Personne n’a encore/);
    await write(bob, words, text, chakras);
  }
  await ana.page.setViewportSize(phone);
  await ana.open('/', 'Ouvrir le grimoire');
  await ana.text(/Pas encore de tendance/).waitFor();
  await ana.scrollTo(ana.button('Voir l’autre ressenti'));
  await look(ana);
  // Le plus ancien des quatre n'est montré qu'à la demande
  assert.equal(await ana.page.getByText(/Un galet de rivière/).or(ana.page.getByLabel(/Un galet de rivière/)).count(), 0);
  await ana.button('Voir l’autre ressenti').click();
  await ana.text(/Un galet de rivière/).waitFor();
  for (const text of [/Avant un entretien/, /Le soir, près du lit/]) {
    const card = (checked) => ana.page.getByRole('switch', { name: text, checked });
    await ana.scrollTo(card(false), -1);
    await card(false).getByRole('button', { name: /Pareil pour moi/ }).click();
    await card(true).waitFor();
  }
  for (const stone of ['ruby', 'amethyst']) {
    const votes = async () => (await list(`/stones/${stone}/feelings`))[0].votes;
    for (let left = 20; left && (await votes()) !== '1'; left--) await ana.page.waitForTimeout(500);
    assert.equal(await votes(), '1', stone);
  }
  await look(ana);
  // Du ressenti à sa fiche, puis retour : la page n'a pas bougé et la tendance est montée
  await ana.scrollTo(ana.button('Rubis'), -1);
  await ana.button('Rubis').click();
  await ana.page.waitForURL(/#\/stones\/ruby$/);
  await ana.text('Les plus partagés').waitFor();
  await ana.page.goBack();
  await ana.scrollTo(ana.text('Les ressentis les plus partagés'), -1);
  await look(ana);
});

step('demander une pierre cherchée en vain, puis retirer son soutien', async (context, ana) => {
  await ana.open('/stones', /Agate/);
  await ana.button('Rechercher').click();
  await ana.focused(/Nom de la pierre/);
  // « Pierre » a des propositions, « Pierre in » n'en a plus : le champ reste choisi, et rien ne se perd
  await ana.page.keyboard.type('Pierre inventée');
  await ana.focused(/Nom de la pierre/);
  assert.equal(await ana.page.getByRole('textbox', { name: /Nom de la pierre/ }).inputValue(), 'Pierre inventée');
  await ana.button('Demander cette pierre').click();
  await ana.page.waitForURL(/#\/requests$/);
  // Le nom cherché y est déjà écrit, accents compris
  const label = /^Nom de la pierre$/;
  const field = ana.page.getByRole('textbox', { name: label });
  // Flutter ne donne à la page le texte d'un champ que s'il est choisi
  await field.focus();
  assert.equal(await field.inputValue(), 'Pierre inventée');
  await look(ana);
  await ana.button('Demander cette pierre').click();
  await ana.text(/« Pierre inventée » est demandée, merci/).waitFor();
  const requests = async () => (await list('/requests')).map(({ name, supports }) => [name, supports]);
  assert.deepEqual(await requests(), [['Pierre inventée', '1']]);
  await look(ana);
  // Un nom du catalogue mène à sa fiche
  await ana.type(label, 'emeraude');
  await ana.button('Lire la fiche Émeraude').waitFor();
  await ana.type(label, '');
  await ana.button(/Je la veux aussi/).click();
  await ana.text(/Aucune demande pour l’instant/).waitFor();
  for (let left = 20; left && (await requests()).length; left--) await ana.page.waitForTimeout(500);
  assert.deepEqual(await requests(), []);
  // Avec Entrée, et sans le bouton
  await ana.type(label, "Œil d'essai");
  await ana.page.keyboard.press('Enter');
  await ana.text(/est demandée, merci/).waitFor();
  await ana.page.goBack();
  await ana.button('Demander cette pierre').waitFor();
});

step('comparer deux pierres, sur téléphone puis sur ordinateur', async (context, ana) => {
  await ana.open('/stones/ruby', 'Les plus partagés');
  // Le compteur de lectures : comparer ne doit rien lire
  const cost = await ana.cost(async () => {
    await ana.button('Comparer avec une autre pierre').click();
    await ana.type(/^Nom de la pierre$/, 'amethyste');
    await look(ana);
    await ana.button('Améthyste').click();
    await ana.text('Comparer deux pierres').waitFor();
    await ana.text('En commun : Calme').waitFor();
    await ana.text('En commun : Couronne').waitFor();
    await look(ana);
    await ana.scrollTo(ana.text('La plus dure : Rubis'));
    await ana.scrollTo(ana.text(/Les sources de chaque donnée/));
    await look(ana);
  });
  assert.equal(cost, 0, 'lectures pour comparer');
  await ana.page.setViewportSize(computer);
  await ana.scrollTo(ana.button('Changer la seconde pierre'), -1);
  await look(ana);
  await ana.button('Changer la seconde pierre').click();
  await ana.type(/^Nom de la pierre$/, 'emer');
  await ana.button('Émeraude').click();
  await ana.text('La plus dure : Rubis').waitFor();
  await look(ana);
  // La page est restée défilée : la carte peut être au-dessus de l'écran
  await ana.scrollTo(ana.button(/^Émeraude\s+Voir la fiche$/), -1);
  await ana.button(/^Émeraude\s+Voir la fiche$/).click();
  await ana.page.waitForURL(/#\/stones\/emerald$/);
  await ana.text(/Un jardin après la pluie/).waitFor();
  // La comparaison s'est refermée : on revient à la fiche d'où l'on venait
  await ana.page.goBack();
  await ana.page.waitForURL(/#\/stones\/ruby$/);
  await ana.text(/Avant un entretien/).waitFor();
  await ana.button('Comparer avec une autre pierre').click();
  await ana.button('Agate').click();
  await ana.text('Comparer deux pierres').waitFor();
  await ana.page.goBack();
  await ana.text(/Avant un entretien/).waitFor();
});

step('dire son ressenti en ligne, puis tout effacer', async (context, ana) => {
  await ana.page.setViewportSize(phone);
  await ana.open('/stones/quartz', /Personne n’a encore/);
  await write(ana, ['Calme'], 'Une nuit tranquille');
  await look(ana);
  assert.equal((await list('/stones/quartz/feelings')).length, 1);
  await eraseAll(ana);
  assert.equal((await list('/stones/quartz/feelings')).length, 0);
  // Ses deux votes et sa demande aussi
  for (const stone of ['ruby', 'amethyst']) assert.equal((await list(`/stones/${stone}/feelings`))[0].votes, '0');
  assert.deepEqual(await list('/requests'), []);
});
