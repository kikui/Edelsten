// tool/tester.sh, avec un faux flutter qui note ses appels : les deux moitiés tournent, un échec dans l'une ou l'autre se voit,
// une moitié arrêtée par manque de mémoire est relancée seule, et les compilateurs sont fermés dès que les tests partent.
// Le tri des tests à lancer est remplacé par un faux dart ; le vrai est essayé par tests-touches.test.js.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import { test } from 'node:test';

const passed = { text: '+12: All tests passed!', code: 0 };
const failed = { text: '+3 -1: test/a_test.dart: un essai [E]\n+11 -1: Some tests failed.', code: 1 };
const compilerKilled = { text: 'The Dart compiler exited unexpectedly.', code: 1 };
const engineKilled = { text: 'un message', code: 247 };

/**
 * Lance la suite dans un faux dépôt ; `halves` : pour chaque moitié, ce que donne chacun de ses passages ; `compilers` : le faux
 * flutter laisse, comme le vrai, un compilateur ouvert pendant les tests ; `choice` : ce que le tri répond, `broken` : la
 * commande du tri qui échoue.
 */
function run(t, { halves = [[passed], [passed]], args = [], compilers = false, choice, broken = '' } = {}) {
  const root = mkdtempSync(join(tmpdir(), 'tester-'));
  t.after(() => rmSync(root, { recursive: true }));
  for (const folder of ['bin', 'tmp', 'prevu', 'depot', 'depot/tool', 'depot/build']) mkdirSync(join(root, folder));
  copyFileSync('../tool/tester.sh', join(root, 'depot/tool/tester.sh'));
  writeFileSync(join(root, 'depot/pubspec.yaml'), 'name: exemple\n');
  halves.forEach((passes, half) => passes.forEach(({ text, code }, pass) => {
    writeFileSync(join(root, `prevu/${half}-${pass + 1}`), `${text}\n`);
    writeFileSync(join(root, `prevu/${half}-${pass + 1}.code`), `${code}`);
  }));
  // Les vrais noms : le script reconnaît ces deux programmes à leur ligne de commande.
  writeFileSync(join(root, 'bin/frontend_server'), '#!/bin/sh\nread -r mot\necho "$1 lit $mot" >> "$RACINE/journal$1"\n', { mode: 0o755 });
  writeFileSync(
    join(root, 'bin/flutter_tester'),
    '#!/bin/sh\necho "$1 teste" >> "$RACINE/journal$1"\ni=0\nwhile [ $i -lt 50 ] && ! grep -q lit "$RACINE/journal$1"; do i=$((i + 1)); sleep 0.1; done\n',
    { mode: 0o755 },
  );
  if (choice !== undefined) {
    const packages = 'flutter/packages/flutter_tools/.dart_tool';
    for (const folder of [packages, 'depot/.dart_tool']) mkdirSync(join(root, folder), { recursive: true });
    writeFileSync(join(root, packages, 'package_config.json'), '{}');
    writeFileSync(join(root, 'depot/.dart_tool/package_config.json'), `{\n  "flutterRoot": "file://${join(root, 'flutter')}",\n  "x": 1\n}\n`);
    writeFileSync(join(root, 'choix'), choice);
  }
  writeFileSync(
    join(root, 'bin/dart'),
    `#!/bin/sh
case "$*" in *--snapshot=*) for mot; do case "$mot" in --snapshot=*) echo > "\${mot#*=}" ;; esac; done; exit 0 ;; esac
shift
echo "$1 $(($# - 1))" >> "$RACINE/tri"
[ "$1" != "${broken}" ] || exit 1
[ "$1" != choisir ] || cat "$RACINE/choix"
`,
    { mode: 0o755 },
  );
  writeFileSync(
    join(root, 'bin/flutter'),
    `#!/bin/sh
[ -f pubspec.yaml ] || exit 9
[ -d build ] && ici=depot || ici=copie
echo "$ici : $*" | sed 's|json:[^ ]*/|json:|' >> "$RACINE/appels"
case "$*" in *'shard-index 0'*) moitie=0 ;; *'shard-index 1'*) moitie=1 ;; *failures-only*) moitie=0 ;; *) exit 0 ;; esac
echo >> "$RACINE/passages$moitie"
passage=$(($(wc -l < "$RACINE/passages$moitie")))
# Au premier passage, la moitié 1 finit après l'autre : une relance trop tôt se verrait.
[ "$moitie-$passage" != 1-1 ] || sleep 0.3
[ "$passage" -eq 1 ] || echo "relance $moitie, moitiés finies : $(($(wc -l < "$RACINE/fins")))" >> "$RACINE/relances"
if [ -n "$COMPILATEURS" ]; then
  sortie=$(pwd -P)/build/isolate_spawning_tester
  sleep 8 2>/dev/null | frontend_server "$moitie" --output-dill "$sortie/child.dill" > /dev/null 2>&1 &
  sleep 1.5
  flutter_tester "$moitie" "$sortie/root.dill"
fi
cat "$RACINE/prevu/$moitie-$passage"
echo >> "$RACINE/fins"
exit "$(cat "$RACINE/prevu/$moitie-$passage.code")"
`,
    { mode: 0o755 },
  );
  const { status, stdout, stderr } = spawnSync('sh', [join(root, 'depot/tool/tester.sh'), ...args], {
    encoding: 'utf8',
    env: { ...process.env, PATH: join(root, 'bin') + delimiter + process.env.PATH, TMPDIR: join(root, 'tmp'), RACINE: root, EDELSTEN_TESTS: join(root, 'memoire'), COMPILATEURS: compilers ? '1' : '' },
  });
  const lines = (name) => {
    try { return readFileSync(join(root, name), 'utf8').trim().split('\n'); } catch { return []; }
  };
  return { status, stdout, stderr, calls: lines('appels').sort(), sorting: lines('tri'), reruns: lines('relances'), journals: [lines('journal0'), lines('journal1')], left: readdirSync(join(root, 'tmp')) };
}

const all = 'test --no-pub --experimental-faster-testing --timeout 30s --reporter failures-only';
const half = `${all} --total-shards 2 --shard-index`;
const marked = (index) => `copie : ${all} --file-reporter json:rapport${index} --total-shards 2 --shard-index ${index}`;

test('lance chaque moitié dans son dossier, avec les options données, et retire la copie', (t) => {
  const { status, stdout, stderr, calls, left } = run(t, { args: ['--fail-fast'] });
  assert.equal(status, 0);
  assert.deepEqual(calls, [`copie : ${half} 1 --fail-fast`, 'depot : pub get', `depot : ${half} 0 --fail-fast`]);
  assert.equal(stdout.match(/All tests passed!/g).length, 2);
  assert.equal(stderr, '');
  assert.deepEqual(left, []);
});

test('ferme le compilateur de chaque moitié quand ses tests partent, jamais avant', { skip: process.platform !== 'linux' }, (t) => {
  const { status, journals, left } = run(t, { compilers: true });
  assert.equal(status, 0);
  assert.deepEqual(journals, [['0 teste', '0 lit quit'], ['1 teste', '1 lit quit']]);
  assert.deepEqual(left, []);
});

for (const failing of [0, 1]) {
  const other = 1 - failing;

  test(`échoue sans relancer si un test de la moitié ${failing} échoue, après avoir fini l'autre`, (t) => {
    const halves = [[passed], [passed]];
    halves[failing] = [failed];
    const { status, stdout, stderr, calls, reruns, left } = run(t, { halves });
    assert.equal(status, 1);
    assert.equal(calls.length, 3);
    assert.deepEqual(reruns, []);
    assert.match(stdout, /un essai \[E\]/);
    assert.match(stderr, /Des tests ont échoué/);
    assert.deepEqual(left, []);
  });

  for (const [who, killed] of Object.entries({ 'le compilateur': compilerKilled, 'le moteur des tests': engineKilled })) {
    test(`relance seule la moitié ${failing} si ${who} manque de mémoire, une fois l'autre finie`, (t) => {
      const halves = [[passed], [passed]];
      halves[failing] = [killed, passed];
      const { status, stderr, calls, reruns, left } = run(t, { halves, args: ['--fail-fast'] });
      assert.equal(status, 0);
      const folder = failing ? 'copie' : 'depot';
      assert.equal(calls.filter((call) => call === `${folder} : ${half} ${failing} --fail-fast`).length, 2);
      assert.equal(calls.filter((call) => call.includes(`shard-index ${other}`)).length, 1);
      assert.deepEqual(reruns, [`relance ${failing}, moitiés finies : 2`]);
      assert.match(stderr, new RegExp(`Moitié ${failing + 1} sur 2 : passée, relancée seule`));
      assert.doesNotMatch(stderr, /échoué/);
      assert.deepEqual(left, []);
    });
  }
}

test('relance les deux moitiés l’une après l’autre si les deux ont manqué de mémoire', (t) => {
  const { status, reruns } = run(t, { halves: [[compilerKilled, passed], [compilerKilled, passed]] });
  assert.equal(status, 0);
  assert.deepEqual(reruns, ['relance 0, moitiés finies : 2', 'relance 1, moitiés finies : 3']);
});

test('échoue si un test échoue dans la moitié relancée', (t) => {
  const { status, stderr } = run(t, { halves: [[passed], [compilerKilled, failed]] });
  assert.equal(status, 1);
  assert.match(stderr, /Des tests ont échoué/);
});

test('échoue si un test échoue dans une moitié, même si l’autre passe une fois relancée', (t) => {
  const { status, stderr, reruns } = run(t, { halves: [[failed], [compilerKilled, passed]] });
  assert.equal(status, 1);
  assert.equal(reruns.length, 1);
  assert.match(stderr, /Des tests ont échoué/);
});

test('ne relance qu’une fois, et dit que la suite n’est pas complète', (t) => {
  const { status, stderr, calls } = run(t, { halves: [[compilerKilled, compilerKilled], [passed]] });
  assert.equal(status, 1);
  assert.equal(calls.length, 4);
  assert.match(stderr, /La suite n'est pas complète/);
  assert.doesNotMatch(stderr, /Des tests ont échoué/);
});

test('dit aussi les tests en échec quand l’autre moitié reste incomplète', (t) => {
  const { status, stderr } = run(t, { halves: [[compilerKilled, compilerKilled], [failed]] });
  assert.equal(status, 1);
  assert.match(stderr, /La suite n'est pas complète/);
  assert.match(stderr, /Des tests ont échoué/);
});

test('ne relance ni une erreur de compilation, ni une moitié tuée après un test en échec', (t) => {
  const { status, calls } = run(t, {
    halves: [[{ text: 'lib/a.dart:1:1: Error: Expected a declaration.', code: 1 }], [{ text: '+3 -1: un essai [E]', code: 247 }]],
  });
  assert.equal(status, 1);
  assert.equal(calls.length, 3);
});

test('ne lance que les tests choisis, dans deux copies marquées, puis garde les réussites', (t) => {
  const { status, calls, sorting, left } = run(t, { choice: '300\ntest/a_test.dart\ntest/b_test.dart\n' });
  assert.equal(status, 0);
  assert.deepEqual(calls, [`${marked(0)} test/a_test.dart test/b_test.dart`, `${marked(1)} test/a_test.dart test/b_test.dart`, 'depot : pub get']);
  assert.deepEqual(sorting, ['choisir 3', 'marquer 5', 'noter 5']);
  assert.deepEqual(left, []);
});

test('peu de tests : une seule moitié', (t) => {
  const { status, calls, sorting } = run(t, { choice: '12\ntest/a_test.dart\n' });
  assert.equal(status, 0);
  assert.deepEqual(calls, [`copie : ${all} --file-reporter json:rapport0 test/a_test.dart`, 'depot : pub get']);
  assert.deepEqual(sorting, ['choisir 3', 'marquer 4', 'noter 4']);
});

test('rien à relancer : réussit sans lancer de test', (t) => {
  const { status, calls, left } = run(t, { choice: '0\n' });
  assert.equal(status, 0);
  assert.deepEqual(calls, ['depot : pub get']);
  assert.deepEqual(left, []);
});

test('--tout : toute la suite, et ses réussites gardées', (t) => {
  const { status, calls, sorting } = run(t, { choice: '0\n', args: ['--tout'] });
  assert.equal(status, 0);
  assert.deepEqual(calls, [marked(0), marked(1), 'depot : pub get']);
  assert.equal(sorting.at(-1), 'noter 5');
});

test('avec une option de flutter test : toute la suite, sans tri', (t) => {
  const { calls, sorting } = run(t, { choice: '0\n', args: ['--name', 'x'] });
  assert.deepEqual(calls, [`copie : ${half} 1 --name x`, 'depot : pub get', `depot : ${half} 0 --name x`]);
  assert.deepEqual(sorting, []);
});

for (const broken of ['choisir', 'marquer']) {
  test(`toute la suite, sans marques, si « ${broken} » échoue`, (t) => {
    const { status, stderr, calls, left } = run(t, { choice: '12\ntest/a_test.dart\n', broken });
    assert.equal(status, 0);
    assert.deepEqual(calls, [`copie : ${half} 1`, 'depot : pub get', `depot : ${half} 0`]);
    assert.match(stderr, /toute la suite est lancée/);
    assert.deepEqual(left, []);
  });
}

test('garde aussi les réussites d’un passage en échec, et échoue', (t) => {
  const { status, sorting } = run(t, { choice: '300\ntest/a_test.dart\n', halves: [[failed], [passed]] });
  assert.equal(status, 1);
  assert.equal(sorting.at(-1), 'noter 5');
});
