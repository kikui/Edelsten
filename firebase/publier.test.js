// tool/publier.sh, avec de faux flutter, npm et npx qui notent leurs appels : ne jamais publier ce qui n'a pas réussi avant.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import { test } from 'node:test';

const real = {
  FIREBASE_API_KEY: 'cle',
  FIREBASE_APP_ID: 'appli',
  FIREBASE_SENDER_ID: '1',
  FIREBASE_PROJECT_ID: 'pierres-exemple',
  FIREBASE_AUTH_DOMAIN: 'pierres.example',
};

/** Lance la commande dans une copie du dépôt ; `failing` : l'appel qui échoue. */
function publish(t, { config, args = [], failing = 'aucun' } = {}) {
  const root = mkdtempSync(join(tmpdir(), 'publier-'));
  t.after(() => rmSync(root, { recursive: true }));
  for (const folder of ['bin', 'tool', 'firebase']) mkdirSync(join(root, folder));
  copyFileSync('../tool/publier.sh', join(root, 'tool/publier.sh'));
  for (const file of ['config.example.json', 'config.essai.json']) copyFileSync(file, join(root, 'firebase', file));
  if (config !== undefined) {
    writeFileSync(join(root, 'firebase/config.json'), typeof config === 'string' ? config : JSON.stringify(config));
  }
  const log = join(root, 'appels');
  for (const tool of ['flutter', 'npm', 'npx', 'java', 'node']) {
    // Le vrai node lit la configuration ; les pages des pierres et la vérification en ligne sont notées, pas lancées
    const pass = tool === 'node' ? `case "$1" in --test | tool/pages.mjs) ;; *) exec '${process.execPath}' "$@" ;; esac\n` : '';
    const script = `#!/bin/sh\n${pass}echo "${tool} $*" >> "$APPELS"\ncase "${tool} $*" in *"$ECHEC"*) exit 1 ;; esac\n`;
    writeFileSync(join(root, 'bin', tool), script, { mode: 0o755 });
  }
  const { status, stderr } = spawnSync('sh', [join(root, 'tool/publier.sh'), ...args], {
    encoding: 'utf8',
    env: { ...process.env, PATH: join(root, 'bin') + delimiter + process.env.PATH, APPELS: log, ECHEC: failing },
  });
  const calls = existsSync(log) ? readFileSync(log, 'utf8').trim().split('\n') : [];
  return { status, stderr, calls, deployed: calls.filter((call) => call.includes('deploy')) };
}

test('teste, compile, vérifie, publie les règles avant le site, puis vérifie en ligne', (t) => {
  const { status, calls } = publish(t, { config: real });
  assert.equal(status, 0);
  assert.deepEqual(calls, [
    'npm ci',
    'npm run navigateur',
    'npx firebase hosting:sites:list --project pierres-exemple --non-interactive',
    'flutter pub get',
    'flutter analyze',
    'flutter test --timeout 30s',
    'npm test',
    'flutter build web --wasm --web-content-hash --output=firebase/public --web-define=SITE_ADDRESS=https://pierres-exemple.web.app/ --dart-define=STONE_PAGES=true --dart-define-from-file=firebase/config.json',
    'node tool/pages.mjs firebase/public https://pierres-exemple.web.app/',
    'npm run verifier-site',
    'npm run essai-hors-ligne',
    'npx firebase deploy --only firestore --project pierres-exemple --non-interactive',
    'npx firebase deploy --only hosting --project pierres-exemple --non-interactive',
    'node --test verifier-site.js',
  ]);
});

for (const failing of [
  'npm ci', 'navigateur', 'sites:list', 'analyze', 'flutter test', 'npm test', 'flutter build', 'pages.mjs', 'verifier-site', 'essai-hors-ligne',
]) {
  test(`ne publie rien si « ${failing} » échoue`, (t) => {
    const { status, calls, deployed } = publish(t, { config: real, failing });
    assert.notEqual(status, 0);
    assert.ok(calls.at(-1).includes(failing));
    assert.deepEqual(deployed, []);
  });
}

test('ne publie pas le site si les règles ne passent pas', (t) => {
  const { status, deployed } = publish(t, { config: real, failing: 'deploy --only firestore' });
  assert.notEqual(status, 0);
  assert.equal(deployed.length, 1);
});

test('dit que le site est publié si seule la vérification en ligne échoue', (t) => {
  const { status, stderr, deployed } = publish(t, { config: real, failing: 'node --test' });
  assert.notEqual(status, 0);
  assert.equal(deployed.length, 2);
  assert.match(stderr, /Le site est publié, mais/);
});

test('--essai fait tout sauf publier, sans demander de projet', (t) => {
  const { status, calls, deployed } = publish(t, { args: ['--essai'] });
  assert.equal(status, 0);
  assert.deepEqual(deployed, []);
  assert.ok(!calls.some((call) => call.startsWith('npx')));
  assert.ok(calls.some((call) => call.endsWith('firebase/config.essai.json')));
  assert.equal(calls.at(-1), 'npm run essai-hors-ligne');
});

test('refuse une configuration absente, illisible, incomplète ou inventée, avant de rien lancer', (t) => {
  const cases = [
    [undefined, /config\.json manque/],
    ['pas du json', /illisible/],
    [{ ...real, FIREBASE_APP_ID: '' }, /il manque FIREBASE_APP_ID/],
    [{ ...real, FIREBASE_PROJECT_ID: 'demo-edelsten' }, /projet inventé/],
    [{ ...real, FIREBASE_EMULATORS: '127.0.0.1' }, /FIREBASE_EMULATORS/],
  ];
  for (const [config, message] of cases) {
    const { status, stderr, calls } = publish(t, { config });
    assert.notEqual(status, 0);
    assert.match(stderr, message);
    assert.deepEqual(calls, []);
  }
});

test('refuse une option inconnue', (t) => {
  const { status, calls } = publish(t, { config: real, args: ['--esai'] });
  assert.notEqual(status, 0);
  assert.deepEqual(calls, []);
});
