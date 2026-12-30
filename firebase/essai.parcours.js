// Une visite complète dans un seul navigateur, de l'accueil à une note enregistrée. Sert surtout à Firefox et à WebKit, le
// moteur de Safari : NAVIGATEUR=firefox ou webkit (npm run essai-navigateurs).
import assert from 'node:assert/strict';
import { mkdirSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { engine, eraseAll, list, scenario, site, write } from './navigateur.js';

const step = scenario('ana');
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

step('dire son ressenti en ligne, puis tout effacer', async (context, ana) => {
  await ana.open('/stones/quartz', /Personne n’a encore/);
  await write(ana, ['Calme'], 'Une nuit tranquille');
  await look(ana);
  assert.equal((await list('/stones/quartz/feelings')).length, 1);
  await eraseAll(ana);
  assert.equal((await list('/stones/quartz/feelings')).length, 0);
});
