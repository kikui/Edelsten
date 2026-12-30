// tool/tester.sh, avec un faux flutter qui note ses appels : les deux moitiés tournent, et un échec dans l'une ou l'autre se voit.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import { test } from 'node:test';

/** Lance la suite dans un faux dépôt ; `failing` : l'appel de flutter qui échoue. */
function run(t, { failing = 'aucun', args = [] } = {}) {
  const root = mkdtempSync(join(tmpdir(), 'tester-'));
  t.after(() => rmSync(root, { recursive: true }));
  for (const folder of ['bin', 'tmp', 'depot', 'depot/tool', 'depot/build']) mkdirSync(join(root, folder));
  copyFileSync('../tool/tester.sh', join(root, 'depot/tool/tester.sh'));
  writeFileSync(join(root, 'depot/pubspec.yaml'), 'name: exemple\n');
  const log = join(root, 'appels');
  writeFileSync(
    join(root, 'bin/flutter'),
    '#!/bin/sh\n[ -f pubspec.yaml ] || exit 9\n[ -d build ] && ici=depot || ici=copie\n' +
      'echo "$ici : $*" >> "$APPELS"\ncase "$*" in *"$ECHEC"*) exit 1 ;; esac\n',
    { mode: 0o755 },
  );
  const { status } = spawnSync('sh', [join(root, 'depot/tool/tester.sh'), ...args], {
    encoding: 'utf8',
    env: {
      ...process.env, PATH: join(root, 'bin') + delimiter + process.env.PATH, TMPDIR: join(root, 'tmp'), APPELS: log, ECHEC: failing,
    },
  });
  return { status, calls: readFileSync(log, 'utf8').trim().split('\n').sort(), left: readdirSync(join(root, 'tmp')) };
}

test('lance chaque moitié dans son dossier, avec les options données, et retire la copie', (t) => {
  const { status, calls, left } = run(t, { args: ['--fail-fast'] });
  const half = 'test --no-pub --experimental-faster-testing --timeout 30s --reporter failures-only --total-shards 2 --shard-index';
  assert.equal(status, 0);
  assert.deepEqual(calls, [`copie : ${half} 1 --fail-fast`, 'depot : pub get', `depot : ${half} 0 --fail-fast`]);
  assert.deepEqual(left, []);
});

for (const failing of ['shard-index 0', 'shard-index 1']) {
  test(`échoue si « ${failing} » échoue, après avoir fini l'autre moitié`, (t) => {
    const { status, calls, left } = run(t, { failing });
    assert.equal(status, 1);
    assert.equal(calls.length, 3);
    assert.deepEqual(left, []);
  });
}
