// tool/tests_touches.dart, sur un petit projet inventé : ce que notent les marques, et quels tests une modification relance.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, dirname, join, resolve } from 'node:path';
import { after, before, test } from 'node:test';

const tool = resolve('../tool/tests_touches.dart');
const flutter = (process.env.PATH ?? '').split(delimiter).map((folder) => join(folder, 'dart')).filter((path) => existsSync(path))
  .map((path) => dirname(dirname(realpathSync(path))))
  .find((root) => existsSync(join(root, 'packages/flutter_tools/.dart_tool/package_config.json')));
const packages = flutter && join(flutter, 'packages/flutter_tools/.dart_tool/package_config.json');
const skip = flutter ? false : 'Flutter absent';

// Compilé une fois pour tous les essais : 20 s, puis moins d'une seconde par commande.
const compiled = join(mkdtempSync(join(tmpdir(), 'outil-')), 'outil.dill');
after(() => rmSync(dirname(compiled), { recursive: true }));
before(() => {
  if (!flutter) return;
  const { status, stderr } = spawnSync(join(flutter, 'bin/dart'), [`--packages=${packages}`, '--snapshot-kind=kernel', `--snapshot=${compiled}`, tool], { encoding: 'utf8' });
  assert.equal(status, 0, stderr);
});

const files = {
  'pubspec.yaml': 'name: exemple\n',
  '.dart_tool/package_config.json': '{"configVersion": 2, "packages": [{"name": "exemple", "rootUri": "../", "packageUri": "lib/", "languageVersion": "3.10"}]}',
  'lib/notes.dart': `import 'couleurs.dart';

// Un commentaire
class Notes extends Base {
  Notes(this.titre);
  Notes.vide() : this('');
  final String titre;
  static final tout = <String>['a'];
  String get nom => '$titre \${Couleurs.fond}';
  set ajout(String mot) => tout.add(mot);
  void vider() => tout.clear();
  Future<int> compter() async => tout.length;
  Iterable<int> suite() sync* { yield 1; }
  T garder<T>(T valeur) => valeur;
}
`,
  'lib/couleurs.dart': `class Couleurs {
  static const fond = 1;
}

abstract class Base {
  String dire() => 'base';
}

int jamais() => 3;
const autre = 2;
`,
  'lib/favoris.dart': 'class Favoris {\n  const Favoris();\n  int compter() => 1;\n}\n',
  'test/support/aide.dart': 'const aide = 1;\n',
  'test/notes_test.dart': "import 'package:exemple/notes.dart';\nimport 'support/aide.dart';\nvoid main() { Notes('a').nom; aide; }\n",
  'test/vues/favoris_test.dart': "import 'package:exemple/favoris.dart';\nvoid main() => const Favoris().compter();\n",
  'assets/data/pierres.json': '[]',
  'assets/images/a.jpg': 'a',
  'README.md': 'Un exemple',
};

/** Un projet, et ses commandes ; les tests y réussissent dès le départ. */
function project(t) {
  const root = realpathSync(mkdtempSync(join(tmpdir(), 'touches-')));
  t.after(() => rmSync(root, { recursive: true }));
  const write = (path, content) => {
    mkdirSync(dirname(join(root, 'depot', path)), { recursive: true });
    writeFileSync(join(root, 'depot', path), content);
  };
  for (const [path, content] of Object.entries(files)) write(path, content);
  const dart = (...args) => {
    const { status, stdout, stderr } = spawnSync(join(flutter, 'bin/dart'), args, { encoding: 'utf8' });
    assert.equal(status, 0, stderr);
    return stdout;
  };
  const state = join(root, 'etat.json');
  const traces = join(root, 'traces');
  const memory = join(root, 'memoire');
  mkdirSync(traces);
  const sort = () => dart(compiled, 'choisir', join(root, 'depot'), state, memory).trimEnd().split('\n');
  /** La durée attendue, en secondes. */
  const expected = () => Number(sort()[0]);
  /** Les tests à relancer. */
  const choose = () => sort().slice(1);
  const suites = { 'test/notes_test.dart': 1, 'test/vues/favoris_test.dart': 2 };
  /** Fait comme si les tests avaient tourné ; `results` : autre chose que « success », « end » : un rapport coupé ou non. */
  const pass = ({ results = {}, end = true } = {}) => {
    choose();
    const code = Object.keys(JSON.parse(readFileSync(state, 'utf8')).code);
    const trace = (name, executed, read) =>
      writeFileSync(join(traces, name.replaceAll('/', '_')), JSON.stringify({ test: name, code: executed.map((path) => code.indexOf(path)), lus: read }));
    trace('test/notes_test.dart', ['lib/notes.dart'], ['build/unit_test_assets/assets/data/pierres.json', '/ailleurs', '']);
    trace('test/vues/favoris_test.dart', ['lib/favoris.dart'], ['build/unit_test_assets/AssetManifest.bin', 'web/absent.html']);
    // Ensemble pendant 2 s, puis le second seul pendant 1 s.
    const report = [
      ...Object.entries(suites).flatMap(([path, id]) => [
        { type: 'suite', suite: { id, path: `/tmp/copie0/${path}` } },
        { type: 'testStart', time: 0, test: { id: id + 10, suiteID: id } },
      ]),
      ...Object.entries(suites).map(([path, id]) => ({ type: 'testDone', time: 1000 + id * 1000, testID: id + 10, result: results[path] ?? 'success' })),
    ];
    if (end) report.push({ type: 'done', success: Object.keys(results).length === 0 });
    writeFileSync(join(root, 'rapport'), report.map((event) => JSON.stringify(event)).join('\n'));
    dart(compiled, 'noter', state, traces, memory, join(root, 'rapport'));
  };
  return { root, write, dart, choose, expected, pass, state, traces };
}

const notes = 'test/notes_test.dart';
const favorites = 'test/vues/favoris_test.dart';

test('ne relance que les tests dont le code, les constantes, les données ou les aides ont changé', { skip }, (t) => {
  const { write, choose, pass } = project(t);
  assert.deepEqual(choose(), [notes, favorites]);
  pass();
  assert.deepEqual(choose(), []);
  const change = (path, from, to) => {
    const before = files[path];
    assert.ok(before.includes(from), from);
    write(path, before.replace(from, to));
    const chosen = choose();
    write(path, before);
    return chosen;
  };
  for (const [path, from, to, expected, why] of [
    ['lib/notes.dart', "=> '$titre", "=> '- $titre", [notes], 'le code exécuté'],
    ['lib/favoris.dart', '=> 1', '=> 2', [favorites], 'le code exécuté'],
    ['lib/notes.dart', '// Un commentaire', '// Un autre', [], 'un commentaire'],
    ['lib/couleurs.dart', 'fond = 1', 'fond = 2', [notes], 'une constante nommée'],
    ['lib/couleurs.dart', 'autre = 2', 'autre = 3', [], 'une constante que personne ne nomme'],
    ['lib/couleurs.dart', '=> 3', '=> 4', [], 'du code jamais exécuté'],
    ['lib/couleurs.dart', "String dire() => 'base';", "String dire() => 'base';\n  String get nom2 => '';", [notes], 'ce dont une classe hérite'],
    ['test/support/aide.dart', '1', '2', [notes], 'une aide importée'],
    ['assets/data/pierres.json', '[]', '[1]', [notes], 'une donnée lue'],
    ['assets/images/a.jpg', 'a', 'b', [favorites], 'une image, pour qui en montre'],
    ['README.md', 'Un', 'Deux', [], 'un texte que rien ne lit'],
    ['pubspec.yaml', 'exemple', 'exemple\n# paquets', [notes, favorites], 'les paquets'],
  ]) assert.deepEqual(change(path, from, to), expected, why);
  assert.deepEqual(choose(), [], 'de retour au code déjà essayé');
  write('assets/images/b.jpg', 'b');
  assert.deepEqual(choose(), [], 'une image de plus');
  write('web/absent.html', 'page');
  assert.deepEqual(choose(), [favorites], 'un fichier cherché en vain');
  write('test/neuf_test.dart', 'void main() {}');
  assert.deepEqual(choose(), ['test/neuf_test.dart', favorites], 'un test nouveau');
});

test('prévoit la durée sans compter deux fois les tests lancés ensemble', { skip }, (t) => {
  const { write, expected, pass } = project(t);
  assert.equal(expected(), 60, 'deux tests jamais mesurés');
  pass();
  assert.equal(expected(), 0);
  write('lib/favoris.dart', files['lib/favoris.dart'].replace('=> 1', '=> 2'));
  assert.equal(expected(), 2);
  write('lib/notes.dart', files['lib/notes.dart'].replace("'a'", "'b'"));
  assert.equal(expected(), 3);
});

test('ne garde ni un test en échec, ni rien d’un passage interrompu', { skip }, (t) => {
  const { choose, pass } = project(t);
  pass({ end: false });
  assert.deepEqual(choose(), [notes, favorites]);
  pass({ results: { [favorites]: 'failure' } });
  assert.deepEqual(choose(), [favorites]);
});

test('les marques ne changent ni ce que fait le code, ni ses lignes, et disent quel fichier s’exécute', { skip }, (t) => {
  const { root, dart, choose, state, traces } = project(t);
  choose();
  const copy = join(root, 'copie');
  cpSync(join(root, 'depot'), copy, { recursive: true });
  dart(compiled, 'marquer', state, traces, join(root, 'depot'), copy);
  for (const path of ['lib/notes.dart', notes]) {
    assert.equal(readFileSync(join(copy, path), 'utf8').split('\n').length, files[path].split('\n').length);
  }
  assert.match(readFileSync(join(copy, notes), 'utf8'), /main\(\) \{marques\.suivre\("test\/notes_test\.dart"\);/);
  assert.match(readFileSync(join(copy, favorites), 'utf8'), /import '\.\.\/marques\.g\.dart' as marques;/);
  writeFileSync(join(copy, 'essai.dart'), `import 'package:exemple/couleurs.dart';
import 'package:exemple/marques.g.dart';
import 'package:exemple/notes.dart';
Future<void> main() async {
  print([Couleurs.fond, autre, ...vus]);
  final notes = Notes.vide()..ajout = 'b';
  print([vus.toList(), notes.nom, await notes.compter(), notes.suite().toList(), notes.garder<num>(2), notes.dire()]);
  notes.vider();
  print([Notes.tout, vus.toList()]);
}
`);
  // 0 : couleurs, 1 : favoris, 2 : notes.
  assert.equal(dart(`--packages=${join(copy, '.dart_tool/package_config.json')}`, join(copy, 'essai.dart')), '[1, 2]\n[[2],  1, 2, [1], 2, base]\n[[], [2, 0]]\n');
});
