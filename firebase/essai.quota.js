// L'offre gratuite de Firebase épuisée pour la journée, dans un navigateur : l'appli dit pourquoi et quand revenir, sans accuser
// le réseau, et garde ce qui est tapé. L'émulateur n'ayant pas de limite, le relais refuse à sa place. Voir essai.ressentis.js.
import assert from 'node:assert/strict';
import { exhaust, list, scenario, write } from './navigateur.js';

const quartz = '/stones/quartz';
const step = scenario('ana', 'bob');
const reached = /la limite quotidienne de l’offre gratuite d’Edelsten est atteinte/;
const when = '(lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche) \\d+(er)? \\S+';

const time = async (context, what, action) => {
  const start = Date.now();
  await action();
  context.diagnostic(`${what} : ${((Date.now() - start) / 1000).toFixed(1)} s`);
};
const noBlame = async (person) => assert.doesNotMatch(await person.screen(), /connexion/i);

step('écritures épuisées : le vote et le ressenti sont refusés, rien de tapé n’est perdu', async (context, ana, bob) => {
  await Promise.all([ana, bob].map((person) => person.open(quartz, /Personne n’a encore/)));
  await write(bob, ['Calme'], 'Texte de bob');
  await ana.open(quartz, /Texte de bob/);
  exhaust('writes');
  await ana.button(/Pareil pour moi/).click();
  await time(context, 'vote refusé', () => ana.text(new RegExp(`Vote non enregistré : .*Réessaye ${when} après \\d+ h`)).waitFor({ timeout: 40_000 }));

  await ana.button('Dire mon ressenti').click();
  await ana.page.getByRole('checkbox', { name: 'Énergie' }).click();
  await ana.type(/Avec tes mots/, 'Texte de ana');
  await ana.type('Pseudo', 'ana');
  await ana.button('Publier').click();
  await time(context, 'ressenti refusé', () => ana.text(new RegExp(`Publication impossible : .*Réessaye ${when} après \\d+ h`)).waitFor({ timeout: 40_000 }));
  await ana.text(/Brouillon gardé/).waitFor();
  await noBlame(ana);
  assert.equal((await list('/stones/quartz/feelings')).length, 1);
});

for (const how of ['flux', 'réponse']) {
  step(`lectures épuisées (${how}) : l’accueil et la fiche le disent`, async (context, ana) => {
    exhaust('reads', how);
    await time(context, 'accueil', () => ana.open('/', reached));
    await ana.text(new RegExp(`La communauté revient ${when} vers \\d+ h`)).waitFor();
    await noBlame(ana);
    await time(context, 'fiche', () => ana.open(quartz, reached));
    await noBlame(ana);
    // Réessayer pour rien doit répondre vite, et dire la même chose
    await ana.button('Réessayer').click();
    await ana.page.waitForTimeout(3000);
    await ana.text(reached).waitFor({ timeout: 1000 });
    await noBlame(ana);
  });
}

step('l’offre revenue : la fiche se relit, le brouillon revient et se publie', async (context, ana) => {
  exhaust();
  await time(context, 'relue', async () => {
    await ana.button('Réessayer').click();
    await ana.text(/Texte de bob/).waitFor({ timeout: 90_000 });
  });
  await ana.button('Dire mon ressenti').click();
  await ana.text(/Brouillon gardé/).waitFor();
  await ana.button('Publier').click();
  await ana.text('ana (toi)').waitFor();
  await ana.text(/Texte de ana/).waitFor();
  assert.equal((await list('/stones/quartz/feelings')).length, 2);
});

step('une lecture refusée au milieu d’un vote se reconnaît aussi', async (context, ana, bob) => {
  await bob.open(quartz, /Texte de ana/);
  exhaust('reads');
  await bob.button(/Pareil pour moi/).click();
  await time(context, 'vote refusé', () => bob.text(new RegExp(`Vote non enregistré : .*Réessaye ${when}`)).waitFor({ timeout: 40_000 }));
  exhaust();
});
