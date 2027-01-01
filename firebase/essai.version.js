// D'une version publiée à la suivante, dans Chromium (`NAVIGATEUR` : un autre) : l'appli ouverte pendant la publication, la personne qui
// revient, puis le réseau coupé. Notes et favoris restent, et ce que chaque étape coûte à l'hébergeur est pesé.
// Sur le site compilé dans public/ (npm run essai-version), suivi d'une version inventée (nouvelle-version.js). `AVANT=dossier` : une vraie
// version d'avant, compilée à part, que public/ remplace alors.
import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { after, before, test } from 'node:test';
import { folder, hosting } from './hebergeur.js';
import { engine, hideBanner, launch, Person } from './navigateur.js';
import { codeOf, filesOf, nextVersion } from './nouvelle-version.js';
import { network } from './reseau.js';

const scratch = mkdtempSync(`${tmpdir()}/edelsten-version-`);
const real = process.env.AVANT;
const old = real || folder;
const next = real ? folder : nextVersion(old, `${scratch}/suivante`);

/** Ce que coûte au plus à l'hébergeur le passage à la version suivante : le code (0,9 Mo), les textes, et la part de miniatures du jour. */
const mostForUpdate = 1400;

const photos = /\/images\/(stones|thumbnails|miniatures)\//;
/** Une pierre dont les images changent entre les deux versions, jamais ouverte avant la publication. */
const nameless = (path) => path.replace(/\.[0-9a-f]{8}(?=\.)/, '');
const stillThere = new Set(filesOf(next));
const changedPictures = filesOf(old).filter((path) => photos.test(path) && !stillThere.has(path)
  && filesOf(next).some((other) => nameless(other) === nameless(path)));

let sent = [];
/** Ce que l'hébergeur fait avant de répondre à une adresse. */
let meanwhile = async () => {};
const host = await hosting((one) => sent.push(one), (path) => meanwhile(path));
const { site } = host;
const kilo = (files) => Math.round(files.reduce((all, { size }) => all + size, 0) / 1000);

let relay;
before(async () => (relay = await network(site)));
after(() => {
  relay?.close();
  host.close();
  rmSync(scratch, { recursive: true, force: true });
});

const wait = async (page, condition, message, seconds = 60) => {
  for (const end = Date.now() + seconds * 1000; !(await condition()); await page.waitForTimeout(300)) assert.ok(Date.now() < end, message);
};

/** Le code de la version gardée sur l'appareil : la liste de ses fichiers y est rangée en dernier. */
const keptCode = (page) => page.evaluate(async () => {
  const saved = await caches.match('precache_manifest.json');
  return saved ? /main\.dart\.[0-9a-f]{8}\.js/.exec(await saved.text())?.[0] : undefined;
});
/** Le code que la page ouverte a chargé. */
const openCode = (page) => page.evaluate(() =>
  performance.getEntriesByType('resource').map(({ name }) => /main\.dart\.[0-9a-f]{8}\.js/.exec(name)?.[0]).find(Boolean));

/** Attend que plus rien ne parte pendant 2 s : le service worker télécharge après la page. */
async function quiet(page) {
  for (let last = -1; last !== sent.length;) {
    last = sent.length;
    await page.waitForTimeout(2000);
  }
}

async function weigh(t, action) {
  sent = [];
  await action();
  const parts = [...sent].sort((a, b) => b.size - a.size).slice(0, 5).map((one) => `${one.path} ${kilo([one])}`);
  t.diagnostic(`${kilo(sent)} ko chez l’hébergeur, ${sent.length} fichiers ; les plus lourds : ${parts.join(', ')}`);
  return sent;
}

/** Un visiteur neuf, dans une fenêtre ordinaire, devant la version d'avant. */
async function visitor(t) {
  host.publish(old);
  relay.restore();
  meanwhile = async () => {};
  const profile = mkdtempSync(`${scratch}/profil-`);
  const context = await launch({ viewport: { width: 400, height: 1400 }, locale: 'fr-FR', proxy: { server: relay.address } }, profile);
  context.setDefaultTimeout(30_000);
  await hideBanner(context);
  const person = new Person('Le visiteur', await context.newPage());
  t.after(() => context.close());
  person.visit = async (path = '/', ready = 'Ouvrir le grimoire') => {
    await person.page.goto('about:blank');
    await person.page.goto(`${site}/#${path}`);
    await person.text(ready).waitFor({ timeout: 60_000 });
  };
  /** Attend que la version de [dossier] soit gardée en entier. */
  person.keeps = (dossier) => wait(person.page, async () => (await keptCode(person.page)) === codeOf(dossier), `la version de ${dossier} n’est pas gardée`);
  person.cut = async (value) => {
    if (value) relay.cut();
    else relay.restore();
    await context.setOffline(value);
  };
  person.look = async (name) => {
    if (!process.env.CAPTURES) return;
    mkdirSync(process.env.CAPTURES, { recursive: true });
    await person.page.waitForTimeout(1500);
    await person.page.screenshot({ path: `${process.env.CAPTURES}/${engine}-${name}.png` });
  };
  return person;
}

/** Ce que chaque navigateur dit d'un fichier qui n'arrive pas, que la page soit réparée ensuite ou non. */
const notLoaded = /module|aborted|Load failed|NetworkError|Failed to fetch/;

/**
 * Une étape part de la précédente : rien après un échec, qui montre ce que le visiteur a sous les yeux. [broken] : l'essai empêche des
 * fichiers d'arriver, le navigateur s'en plaint à raison.
 */
function steps(t, person, { broken = false } = {}) {
  let failed = false;
  return (name, run) => t.test(name, async (step) => {
    if (failed) return step.skip('une étape d’avant a échoué');
    try {
      await run(step);
      assert.deepEqual(person.errors.filter((text) => !broken || !notLoaded.test(text)), [], 'erreurs dans le navigateur');
    } catch (error) {
      failed = true;
      step.diagnostic(await person.report());
      await person.look('echec');
      throw error;
    }
  });
}

const note = 'Écrite avant la publication';
async function write(person, text) {
  await person.button('Nouvelle note').click();
  await person.focused('Ta note');
  await person.typeSurely('Ta note', text);
  await person.button('Enregistrer').click();
  await person.text(text).waitFor();
}
/** Ce qui est gardé sur l'appareil se voit : les notes, et le favori. */
async function keepsMine(person, notes) {
  await person.visit('/notes', notes[0]);
  for (const text of notes) await person.text(text).waitFor();
  await person.visit('/stones', /Agate/);
  await person.button('Favoris Onglet 3 sur 3').click();
  await person.button('Rubis, Le corindon rouge').waitFor();
}

test('l’appli ouverte pendant la publication, puis rouverte, puis sans réseau', async (t) => {
  const person = await visitor(t);
  const { page } = person;
  const step = steps(t, person);
  await step('avant : une note, un favori, l’appli gardée sur l’appareil', async (s) => {
    await weigh(s, async () => {
      await person.visit();
      await person.keeps(old);
      await person.visit('/stones/ruby', 'Partager');
      await page.getByRole('button', { name: 'Ajouter aux favoris' }).click();
      await page.getByRole('button', { name: 'Retirer des favoris' }).waitFor();
      // Par la liste : ouverte à son adresse, la page des notes n'a pas d'onglets
      await person.visit('/stones', /Agate/);
      await person.button('Notes Onglet 2 sur 3').click();
      await person.text(/Aucune note pour l’instant/).waitFor();
      await write(person, note);
      await quiet(page);
    });
    assert.equal(await openCode(page), codeOf(old));
  });
  await step('la version suivante est publiée : l’appli ouverte continue, note comprise', async (s) => {
    host.publish(next);
    await weigh(s, async () => {
      await write(person, 'Écrite pendant la publication');
      await person.button('Pierres Onglet 1 sur 3').click();
      await person.text(/Agate/).waitFor();
      await quiet(page);
    });
    await person.look('ouverte');
    assert.equal(await openCode(page), codeOf(old), 'la page ne s’est pas rechargée seule');
  });
  await step('dans l’appli ouverte, une pierre dont la photo vient de changer a une image', async (s) => {
    if (real && !changedPictures.length) return s.skip('aucune photo ne change entre ces deux versions');
    assert.ok(changedPictures.length, 'aucune photo ne change : l’essai ne prouve rien');
    const broken = await page.evaluate(async (paths) => {
      const answers = await Promise.all(paths.map((path) => fetch(path).then(({ ok }) => ok, () => false)));
      return paths.filter((_, i) => !answers[i]);
    }, changedPictures.slice(0, 30));
    assert.deepEqual(broken, []);
  });
  await step('la personne revient : la version suivante, et seulement ce qui a changé', async (s) => {
    const files = await weigh(s, async () => {
      await person.visit();
      assert.equal(await openCode(page), codeOf(next));
      await person.keeps(next);
      await quiet(page);
    });
    const before = new Set(filesOf(old));
    const again = files.map(({ path }) => path).filter((path) => before.has(path) && /\.[0-9a-f]{8}(\.|$)/.test(path) && !photos.test(path));
    assert.deepEqual(again, [], 'téléchargés de nouveau sans avoir changé');
    assert.ok(kilo(files) <= mostForUpdate, `${kilo(files)} ko, ${mostForUpdate} au plus`);
    await keepsMine(person, [note, 'Écrite pendant la publication']);
  });
  await step('puis sans réseau : la version suivante s’ouvre, notes et favoris compris', async () => {
    await person.cut(true);
    await person.visit();
    assert.equal(await openCode(page), codeOf(next));
    await person.visit('/stones', /Agate/);
    await person.look('sans-reseau');
    await person.visit('/stones/quartz', 'Quartz');
    await keepsMine(person, [note, 'Écrite pendant la publication']);
    await person.visit('/notes', note);
    await write(person, 'Écrite sans réseau');
    await person.cut(false);
    await keepsMine(person, [note, 'Écrite pendant la publication', 'Écrite sans réseau']);
  });
});

test('le réseau tarde : la version d’avant s’ouvre, la suivante se garde derrière, puis s’ouvre sans réseau', async (t) => {
  const person = await visitor(t);
  const { page } = person;
  const step = steps(t, person);
  await step('une visite, la publication, puis un retour où la page tarde', async () => {
    await person.visit();
    await person.keeps(old);
    host.publish(next);
    let first = true;
    meanwhile = async (path) => {
      if (path !== 'index.html' || !first) return;
      first = false;
      await new Promise((resolve) => setTimeout(resolve, 7000));
    };
    await person.visit();
    assert.equal(await openCode(page), codeOf(old));
    await person.keeps(next);
    await quiet(page);
  });
  await step('sans réseau, la version suivante s’ouvre en entier', async () => {
    await person.cut(true);
    await person.visit();
    assert.equal(await openCode(page), codeOf(next));
    await person.visit('/stones', /Agate/);
  });
});

test('le réseau coupe au milieu de la mise à jour : la version d’avant s’ouvre encore', async (t) => {
  const person = await visitor(t);
  const { page } = person;
  const step = steps(t, person, { broken: true });
  await step('une visite, la publication, puis la page reçue sans son code', async () => {
    await person.visit();
    await person.keeps(old);
    host.publish(next);
    meanwhile = async (path) => path === codeOf(next) && person.cut(true);
    await page.goto('about:blank');
    await page.goto(`${site}/`);
    await page.getByText('Edelsten n\'a pas pu s\'ouvrir').waitFor();
    await page.getByRole('button', { name: 'Réessayer' }).click();
    await person.text('Ouvrir le grimoire').waitFor({ timeout: 60_000 });
    assert.equal(await openCode(page), codeOf(old));
  });
});

// Le moment où la publication tombe : juste après la page, ou une fois le code reçu, avant ses textes
for (const [name, moment] of [['le code', /^main\.dart\./], ['les textes', /^assets\/(AssetManifest|FontManifest)/], ['le catalogue', /\/data\/stones\./]]) {
  // C'est la page d'avant qui se répare : rien à voir avec une version plus ancienne que ce correctif
  test(`première visite, la publication tombe avant ${name} : l’appli s’ouvre`, { skip: !!real }, async (t) => {
    const person = await visitor(t);
    await steps(t, person, { broken: true })('ouvrir', async (s) => {
      let published = false;
      meanwhile = async (path) => {
        if (published || !moment.test(path)) return;
        published = true;
        host.publish(next);
      };
      await person.page.goto(`${site}/#/stones`);
      await person.text(/^Agate/).waitFor({ timeout: 45_000 });
      assert.ok(published);
      s.diagnostic(`ouverte avec ${await openCode(person.page) === codeOf(next) ? 'la version suivante' : 'la version d’avant'}`);
    });
  });
}
