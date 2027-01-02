// ignore_for_file: depend_on_referenced_packages, avoid_print
// Dit quels fichiers de test relancer, pour tool/tester.sh : ceux qui n'ont pas déjà réussi avec exactement les mêmes fichiers.
// Fonctionnement et limites : docs/tests.md. `analyzer` et `crypto` viennent de l'outil Flutter (--packages), pas du projet.
//
//   choisir <dossier> <état> <mémoire>             écrit les empreintes du dossier, affiche les tests à lancer
//   marquer <état> <traces> <original> <copie>…    fait noter à chaque copie ce que ses tests exécutent et lisent
//   noter <état> <traces> <mémoire> <rapport>…     garde ce dont dépendent les tests qui viennent de réussir
import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:crypto/crypto.dart';

typedef Json = Map<String, dynamic>;

/// Ce qu'un test réussi laisse derrière lui par état du dépôt : plusieurs branches s'en servent à la fois.
const keptPerTest = 12;

/// La durée supposée d'un fichier de test jamais mesuré : un peu plus que la moyenne.
const secondsOfNewTest = 30;

/// Hors du code et des fichiers lus, ce qui change tout : paquets, réglages des tests, et cet outil.
const shared = [
  'pubspec.yaml',
  'pubspec.lock',
  'dart_test.yaml',
  'test/flutter_test_config.dart',
  'tool/tests_touches.dart',
];

void main(List<String> args) {
  switch (args) {
    case ['choisir', final folder, final state, final memory]:
      choose(folder, File(state), memory);
    case ['marquer', final state, final traces, final original, ...final copies]
        when copies.isNotEmpty:
      for (final copy in copies) {
        mark(readJson(File(state)), traces, original, copy);
      }
    case ['noter', final state, final traces, final memory, ...final reports]
        when reports.isNotEmpty:
      remember(readJson(File(state)), traces, memory, reports);
      if (Directory(memory).existsSync()) forgetOld(memory);
    default:
      stderr.writeln('Commande inconnue : ${args.join(' ')}');
      exit(64);
  }
}

// --- Choisir -------------------------------------------------------------------------------------------------------------

void choose(String folder, File stateFile, String memory) {
  final state = describe(folder);
  stateFile.writeAsStringSync(jsonEncode(state));
  final current = Current(folder, state, memory);
  final tests = (state['tests'] as Json).keys;
  var seconds = 0.0;
  final chosen = <String>[];
  for (final test in tests) {
    final records = recordsOf(memory, state, test);
    final valid = records.where(
      (file) => current.matches(test, readJson(file)),
    );
    if (valid.firstOrNull case final record?) {
      // Le plus récemment utile reste, les autres partent les premiers.
      record.setLastModifiedSync(DateTime.now());
      continue;
    }
    chosen.add(test);
    final last = records.firstOrNull;
    seconds += last == null
        ? secondsOfNewTest
        : readJson(last)['seconds'] as num;
  }
  // Première ligne : la durée attendue.
  print(seconds.ceil());
  chosen.forEach(print);
  stderr.writeln(
    '${tests.length - chosen.length} fichiers de test sur ${tests.length} ont déjà réussi avec exactement ce code : '
    '${chosen.isEmpty ? 'rien à relancer' : '${chosen.length} à lancer'}.',
  );
}

Directory folderOf(String memory, Json state, String test) => Directory(
  '$memory/${state['shared']}/${test.replaceAll(RegExp('[^a-zA-Z0-9]'), '_')}',
);

/// Les réussites gardées pour ce test, la plus récente d'abord.
List<File> recordsOf(String memory, Json state, String test) {
  final folder = folderOf(memory, state, test);
  if (!folder.existsSync()) return [];
  final files = folder.listSync().whereType<File>().where(
    (file) => file.path.endsWith('.json'),
  );
  final dates = {for (final file in files) file: file.lastModifiedSync()};
  return dates.keys.toList()..sort((a, b) => dates[b]!.compareTo(dates[a]!));
}

/// L'état du dossier, comparé à ce dont dépendait un test quand il a réussi.
class Current {
  Current(this.folder, this.state, this.memory);

  final String folder;
  final String memory;
  final Json state;
  final _read = <String, String>{};
  final _images = <String, bool>{};

  bool matches(String test, Json record) =>
      (state['tests'] as Json)[test]['hash'] == record['test'] &&
      _same(
        record['code'] as Json,
        (path) => (state['code'] as Json)[path]?['hash'],
      ) &&
      _same(
        record['constants'] as Json,
        (name) => (state['constants'] as Json)[name]?['hash'],
      ) &&
      _same(record['read'] as Json, hashOfRead) &&
      (record['images'] == null || _sameImages(record['images'] as String));

  /// Une même liste d'images sert à presque tous les tests : gardée une fois, à côté d'eux.
  bool _sameImages(String list) => _images.putIfAbsent(list, () {
    final file = File('$memory/images/$list.json');
    return file.existsSync() && hasImages(readJson(file));
  });

  bool _same(Json before, Object? Function(String) now) =>
      before.entries.every((entry) => now(entry.key) == entry.value);

  String hashOfRead(String path) =>
      _read.putIfAbsent(path, () => hashPath('$folder/$path'));

  /// Les images du dépôt. Une image de plus ne change rien pour un test qui ne lit pas la donnée qui la nomme, sauf une
  /// variante pour écran dense (2.0x/), que Flutter choisit seul.
  late final Map<String, String> images = {
    for (final file in imageFiles('$folder/$imageFolder'))
      file: hashOfRead('$imageFolder/$file'),
  };

  bool hasImages(Json before) =>
      _same(before, (path) => images[path]) &&
      !images.keys.any(
        (path) =>
            !before.containsKey(path) &&
            RegExp(r'(^|/)[\d.]+x/').hasMatch(path),
      );
}

const imageFolder = 'assets/images';

List<String> imageFiles(String folder) => [
  if (Directory(folder).existsSync())
    for (final file in Directory(
      folder,
    ).listSync(recursive: true).whereType<File>())
      file.path.substring(folder.length + 1),
]..sort();

/// Un fichier, ou tout ce que contient un dossier : noms et contenus.
String hashPath(String path) {
  switch (FileSystemEntity.typeSync(path)) {
    case FileSystemEntityType.file:
      return md5.convert(File(path).readAsBytesSync()).toString();
    case FileSystemEntityType.directory:
      final files = Directory(path).listSync(recursive: true).whereType<File>();
      final paths = [for (final file in files) file.path]..sort();
      return hashText(
        [
          for (final file in paths)
            '${file.substring(path.length)} ${hashPath(file)}',
        ].join('\n'),
      );
    default:
      return 'absent';
  }
}

String hashText(String text) => md5.convert(utf8.encode(text)).toString();

Json readJson(File file) => jsonDecode(file.readAsStringSync()) as Json;

// --- Décrire le code -----------------------------------------------------------------------------------------------------

CompilationUnit parse(String path) => parseString(
  content: File(path).readAsStringSync(),
  featureSet: FeatureSet.latestLanguageVersion(),
  path: File(path).absolute.path,
  throwIfDiagnostics: false,
).unit;

List<String> dartFiles(String folder, String part) {
  final root = Directory('$folder/$part');
  if (!root.existsSync()) return [];
  return [
    for (final file in root.listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart')) file.path.substring(folder.length + 1),
  ]..sort();
}

/// Les mots du code d'un morceau, sans commentaires ni mise en forme ; `without` : des passages laissés de côté.
Iterable<Token> tokensOf(
  Token first,
  Token last, [
  List<AstNode> without = const [],
]) sync* {
  for (Token? token = first; token != null; token = token.next) {
    if (!without.any(
      (node) => token!.offset >= node.offset && token.end <= node.end,
    ))
      yield token;
    if (token == last || token.isEof) return;
  }
}

String hashTokens(Iterable<Token> tokens) =>
    hashText(tokens.map((token) => token.lexeme).join(' '));

Set<String> namesIn(Iterable<Token> tokens) => {
  for (final token in tokens)
    if (token.isIdentifier) token.lexeme,
};

/// Les empreintes de tout ce dont un test peut dépendre.
Json describe(String folder) {
  final units = {
    for (final part in ['lib', 'test'])
      for (final path in dartFiles(folder, part)) path: parse('$folder/$path'),
  };
  final parents = {
    for (final unit in units.values)
      for (final declaration in unit.declarations) ...parentsOf(declaration),
  };
  final constants = <String, Json>{};
  final code = <String, Json>{};
  units.forEach((path, unit) {
    if (!path.startsWith('lib/')) return;
    final tokens = tokensOf(unit.beginToken, unit.endToken);
    code[path] = {
      'hash': hashTokens(tokens),
      'names': namesIn(tokens).toList(),
    };
    for (final declaration in unit.declarations) {
      final (:names, :tokens) = constantPart(declaration, parents);
      for (final name in names) {
        // Deux extensions peuvent donner le même nom : elles comptent ensemble.
        final before = constants['$path $name'];
        final hash = hashTokens(tokens);
        constants['$path $name'] = {
          'hash': before == null ? hash : hashText('${before['hash']}$hash'),
          'names': {...?before?['names'] as List?, ...namesIn(tokens)}.toList(),
        };
      }
    }
  });
  return {
    'folder': folder,
    'shared': hashText(
      [
        flutterVersion(folder),
        for (final path in shared) hashPath('$folder/$path'),
      ].join('\n'),
    ),
    'code': code,
    'constants': constants,
    'tests': {
      for (final path in units.keys)
        if (path.startsWith('test/') && path.endsWith('_test.dart'))
          path: describeTest(folder, path, units),
    },
  };
}

String flutterVersion(String folder) {
  final config = File('$folder/.dart_tool/package_config.json');
  final version = config.existsSync()
      ? readJson(config)['flutterVersion']
      : null;
  return '$version ${Platform.version}';
}

/// Un test et les fichiers de test/ qu'il importe, de proche en proche.
Json describeTest(
  String folder,
  String test,
  Map<String, CompilationUnit> units,
) {
  final seen = <String>{};
  void visit(String path) {
    final unit = units[path];
    if (unit == null || !seen.add(path)) return;
    for (final directive in unit.directives.whereType<UriBasedDirective>()) {
      final uri = Uri.tryParse(directive.uri.stringValue ?? '');
      if (uri != null && !uri.hasScheme)
        visit(Uri.parse(path).resolveUri(uri).path);
    }
  }

  visit(test);
  final paths = seen.toList()..sort();
  return {
    'hash': hashText(
      [
        for (final path in paths)
          '$path ${hashTokens(tokensOf(units[path]!.beginToken, units[path]!.endToken))}',
      ].join('\n'),
    ),
    'names': {
      for (final path in paths)
        ...namesIn(tokensOf(units[path]!.beginToken, units[path]!.endToken)),
    }.toList(),
  };
}

Set<String> parentsOf(CompilationUnitMember declaration) {
  final clauses = switch (declaration) {
    ClassDeclaration() => [
      declaration.extendsClause,
      declaration.withClause,
      declaration.implementsClause,
    ],
    ClassTypeAlias() => [
      declaration.superclass,
      declaration.withClause,
      declaration.implementsClause,
    ],
    MixinDeclaration() => [declaration.onClause, declaration.implementsClause],
    EnumDeclaration() => [declaration.withClause, declaration.implementsClause],
    _ => const <AstNode?>[],
  };
  return {
    for (final clause in clauses.nonNulls)
      ...namesIn(tokensOf(clause.beginToken, clause.endToken)),
  };
}

List<ClassMember>? membersOf(CompilationUnitMember declaration) {
  final body = switch (declaration) {
    ClassDeclaration() => declaration.body,
    MixinDeclaration() => declaration.body,
    ExtensionDeclaration() => declaration.body,
    ExtensionTypeDeclaration() => declaration.body,
    EnumDeclaration(:final body) => body,
    _ => null,
  };
  return switch (body) {
    BlockClassBody() => body.members,
    EnumBody() => body.members,
    _ => null,
  };
}

/// Ce qui peut changer un test sans qu'aucune marque ne s'exécute : constantes, enums, objets `const`, en-têtes des classes,
/// et ce qu'une classe donne à celles qui en héritent. `names` : par quels mots on s'en sert.
({Set<String> names, List<Token> tokens}) constantPart(
  CompilationUnitMember declaration,
  Set<String> parents,
) {
  List<Token> keep([List<AstNode> without = const []]) =>
      tokensOf(declaration.beginToken, declaration.endToken, without).toList();
  switch (declaration) {
    case FunctionDeclaration():
      return (names: {}, tokens: []);
    case TopLevelVariableDeclaration(:final variables):
      return variables.isConst
          ? (
              names: {
                for (final variable in variables.variables)
                  variable.name.lexeme,
              },
              tokens: keep(),
            )
          : (names: {}, tokens: []);
    default:
  }
  final members = membersOf(declaration) ?? const [];
  final name = switch (declaration) {
    ClassDeclaration(:final namePart) ||
    EnumDeclaration(:final namePart) ||
    ExtensionTypeDeclaration(:final namePart) => namePart.typeName.lexeme,
    MixinDeclaration(:final name) => name.lexeme,
    ExtensionDeclaration(:final name) => name?.lexeme,
    TypeAlias(:final name) => name.lexeme,
    _ => null,
  };
  final names = {
    ?name,
    // Une extension agit sans être nommée.
    if (declaration is ExtensionDeclaration)
      for (final member in members)
        if (member is MethodDeclaration) member.name.lexeme,
  };
  final constructors = members.whereType<ConstructorDeclaration>().where(
    (member) => member.factoryKeyword == null,
  );
  final everyBuildIsMarked =
      constructors.isNotEmpty &&
      constructors.every((member) => markOf(member) != null);
  final inherited = declaration is! ClassDeclaration || parents.contains(name);
  return (
    names: names,
    tokens: keep([
      for (final member in members)
        if (switch (member) {
          ConstructorDeclaration() => markOf(member) != null && !inherited,
          MethodDeclaration() => !inherited,
          FieldDeclaration(:final isStatic, :final fields) =>
            isStatic ? !fields.isConst : everyBuildIsMarked && !inherited,
          _ => false,
        })
          member
        else if (member
            case MethodDeclaration(:final body) ||
                ConstructorDeclaration(:final body)
            when markOf(member) != null)
          body,
    ]),
  );
}

// --- Marquer -------------------------------------------------------------------------------------------------------------

/// Où écrire la marque d'un morceau de code : il n'est exécuté que si elle l'est. Rien s'il n'y a pas d'endroit possible.
List<(int, int, String Function(String mark))>? markOf(AstNode node) {
  switch (node) {
    case FunctionDeclaration(:final functionExpression):
      return _markOfBody(functionExpression.body);
    case MethodDeclaration(:final body):
      return _markOfBody(body);
    case ConstructorDeclaration(:final body):
      if (node.constKeyword != null || node.externalKeyword != null)
        return null;
      if (body is! EmptyFunctionBody) return _markOfBody(body);
      final redirects =
          node.redirectedConstructor != null ||
          node.factoryKeyword != null ||
          node.initializers.any(
            (initializer) => initializer is RedirectingConstructorInvocation,
          );
      return redirects ? null : [(body.offset, body.end, (mark) => '{$mark;}')];
    case VariableDeclaration(:final initializer?):
      return _markOfExpression(initializer);
    default:
      return null;
  }
}

List<(int, int, String Function(String))>? _markOfBody(FunctionBody body) =>
    switch (body) {
      BlockFunctionBody(:final block) => [
        (block.leftBracket.end, block.leftBracket.end, (mark) => '$mark;'),
      ],
      ExpressionFunctionBody(:final expression) => _markOfExpression(
        expression,
      ),
      _ => null,
    };

/// Garde le type et le contexte de l'expression, `void` compris.
List<(int, int, String Function(String))> _markOfExpression(
  Expression expression,
) => [
  (expression.offset, expression.offset, (mark) => '$mark ? ('),
  (expression.end, expression.end, (mark) => ') : throw 0'),
];

/// Tous les morceaux de code marqués d'un fichier.
Iterable<AstNode> markedIn(CompilationUnit unit) sync* {
  Iterable<VariableDeclaration> variables(VariableDeclarationList list) =>
      list.isConst ? const [] : list.variables;
  for (final declaration in unit.declarations) {
    switch (declaration) {
      case FunctionDeclaration():
        yield declaration;
      case TopLevelVariableDeclaration(variables: final list):
        yield* variables(list);
      default:
        for (final member in membersOf(declaration) ?? const <ClassMember>[]) {
          if (member is! FieldDeclaration) yield member;
          if (member is FieldDeclaration && member.isStatic)
            yield* variables(member.fields);
        }
    }
  }
}

/// Écrit les marques d'un fichier sans changer le numéro d'aucune ligne.
String markFile(
  String content,
  CompilationUnit unit,
  String import,
  String mark,
  Iterable<AstNode> nodes,
) {
  final start = unit.directives.isEmpty ? 0 : unit.directives.last.end;
  final edits = [
    (start, start, import),
    for (final node in nodes)
      for (final (from, to, write)
          in markOf(node) ?? const <(int, int, String Function(String))>[])
        (from, to, write(mark)),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  final marked = StringBuffer();
  var done = 0;
  for (final (from, to, text) in edits) {
    marked
      ..write(content.substring(done, from))
      ..write(text);
    done = to;
  }
  marked.write(content.substring(done));
  return marked.toString();
}

void mark(Json state, String traces, String original, String copy) {
  final package = RegExp(
    r'^name:\s*(\w+)',
    multiLine: true,
  ).firstMatch(File('$copy/pubspec.yaml').readAsStringSync())![1];
  final codes = (state['code'] as Json).keys.toList();
  for (final (index, path) in codes.indexed) {
    final file = File('$copy/$path');
    final unit = parse(file.path);
    file.writeAsStringSync(
      markFile(
        file.readAsStringSync(),
        unit,
        "import 'package:$package/marques.g.dart' as marques;",
        'marques.vu($index)',
        markedIn(unit),
      ),
    );
  }
  File('$copy/lib/marques.g.dart').writeAsStringSync(
    'final vus = <int>{};\nbool vu(int fichier) => vus.add(fichier) || true;\n',
  );
  File('$copy/test/marques.g.dart').writeAsStringSync(
    _startOfTests
        .replaceAll('{paquet}', package!)
        .replaceAll('{traces}', jsonEncode(traces))
        .replaceAll('{original}', jsonEncode(original)),
  );
  for (final path in (state['tests'] as Json).keys) {
    final file = File('$copy/$path');
    final unit = parse(file.path);
    final main = unit.declarations.whereType<FunctionDeclaration>().where(
      (function) => function.name.lexeme == 'main',
    );
    final up = '../' * (path.split('/').length - 2);
    file.writeAsStringSync(
      markFile(
        file.readAsStringSync(),
        unit,
        "import '${up}marques.g.dart' as marques;",
        'marques.suivre(${jsonEncode(path)})',
        main,
      ),
    );
  }
}

/// Chargé par chaque fichier de test de la copie : note à la fin les fichiers de lib/ exécutés et les fichiers lus.
/// Un test qui lit le code comme un texte reçoit l'original, sans marques.
const _startOfTests = r'''
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:{paquet}/marques.g.dart';

const _traces = {traces};
const _original = {original};

bool suivre(String test) {
  final lus = <String>{};
  IOOverrides.global = _Lectures(lus);
  tearDownAll(() {
    final nom = '${test.replaceAll('/', '_')}.${pid}.${DateTime.now().microsecondsSinceEpoch}';
    File('$_traces/$nom').writeAsStringSync(jsonEncode({'test': test, 'code': vus.toList(), 'lus': lus.toList()}));
  });
  return true;
}

base class _Lectures extends IOOverrides {
  _Lectures(this.lus);
  final Set<String> lus;
  final _dossier = Directory.current.path;

  String _note(String path) {
    final court = path.startsWith('$_dossier/') ? path.substring(_dossier.length + 1) : path;
    if (court.startsWith('/')) return path;
    lus.add(court);
    return court.startsWith('lib/') || court.startsWith('test/') ? '$_original/$court' : path;
  }

  @override
  File createFile(String path) => super.createFile(_note(path));
  @override
  Directory createDirectory(String path) => super.createDirectory(_note(path));
}
''';

// --- Noter ---------------------------------------------------------------------------------------------------------------

void remember(Json state, String traces, String memory, List<String> reports) {
  final outcome = Outcome();
  for (final report in reports) {
    outcome.add(File(report));
  }
  final code = (state['code'] as Json).keys.toList();
  final current = Current(state['folder'] as String, state, memory);
  final executed = <String, Set<String>>{};
  final read = <String, Set<String>>{};
  for (final file in Directory(traces).listSync().whereType<File>()) {
    final trace = readJson(file);
    executed.putIfAbsent(trace['test'] as String, () => {}).addAll([
      for (final index in trace['code'] as List) code[index as int],
    ]);
    read
        .putIfAbsent(trace['test'] as String, () => {})
        .addAll((trace['lus'] as List).cast<String>());
  }
  String? images;
  for (final test in (state['tests'] as Json).keys) {
    final seconds = outcome.secondsOf(test);
    if (seconds == null || !executed.containsKey(test)) continue;
    final sources = read[test]!.expand(sourcesOf).toSet();
    final showsImages = sources.remove(imageFolder);
    if (showsImages) images ??= keepImages(memory, current.images);
    final record = {
      'seconds': seconds,
      'test': state['tests'][test]['hash'],
      'code': {
        for (final path in executed[test]!) path: state['code'][path]['hash'],
      },
      'constants': constantsOf(state, test, executed[test]!),
      'read': {for (final path in sources) path: current.hashOfRead(path)},
      if (showsImages) 'images': images,
    };
    final folder = folderOf(memory, state, test)..createSync(recursive: true);
    writeWhole(
      '${folder.path}/${hashText(jsonEncode({...record, 'seconds': null}))}.json',
      record,
    );
    for (final old in recordsOf(memory, state, test).skip(keptPerTest)) {
      old.deleteSync();
    }
  }
}

/// Ce qui n'a pas servi depuis un mois : paquets ou Flutter d'avant, listes d'images d'avant.
void forgetOld(String memory) {
  final limit = DateTime.now().subtract(const Duration(days: 30));
  bool isOld(FileSystemEntity entity) =>
      entity.statSync().modified.isBefore(limit);
  for (final folder in Directory(memory).listSync().whereType<Directory>()) {
    if (RegExp(r'/[0-9a-f]{32}$').hasMatch(folder.path) && isOld(folder))
      folder.deleteSync(recursive: true);
  }
  final images = Directory('$memory/images');
  if (images.existsSync())
    images
        .listSync()
        .whereType<File>()
        .where(isOld)
        .forEach((file) => file.deleteSync());
}

String keepImages(String memory, Map<String, String> images) {
  final list = hashText(jsonEncode(images));
  Directory('$memory/images').createSync(recursive: true);
  writeWhole('$memory/images/$list.json', images);
  return list;
}

/// Écrit à côté puis renomme : une autre suite peut lire au même moment.
void writeWhole(String path, Object content) => File('$path.$pid')
  ..writeAsStringSync(jsonEncode(content))
  ..renameSync(path);

/// Les constantes que ces fichiers nomment, et celles que ces constantes nomment à leur tour.
Json constantsOf(Json state, String test, Set<String> executed) {
  final byName = <String, List<String>>{};
  final constants = state['constants'] as Json;
  for (final key in constants.keys) {
    byName.putIfAbsent(key.substring(key.indexOf(' ') + 1), () => []).add(key);
  }
  final found = <String, dynamic>{};
  final names = <String>{};
  final waiting = <dynamic>[
    ...state['tests'][test]['names'] as List,
    for (final path in executed) ...state['code'][path]['names'] as List,
  ];
  while (waiting.isNotEmpty) {
    final name = waiting.removeLast() as String;
    if (!names.add(name)) continue;
    for (final key in byName[name] ?? const <String>[]) {
      found[key] = constants[key]['hash'];
      waiting.addAll(constants[key]['names'] as List);
    }
  }
  return found;
}

/// Ce que lit un test, ramené aux fichiers du dépôt : Flutter lui donne les images et les données par une copie dans build/.
Iterable<String> sourcesOf(String path) sync* {
  const bundle = 'build/unit_test_assets/';
  if (path.isEmpty) return; // Un fichier qui n'existe qu'en mémoire.
  if (!path.startsWith('build/')) {
    yield path;
  } else if (path.startsWith(bundle)) {
    final asset = path.substring(bundle.length);
    // Cette liste précède toute image, que le moteur lit ensuite lui-même, sans passer par Dart.
    if (asset.startsWith('AssetManifest')) yield imageFolder;
    if (asset.startsWith('assets/')) yield asset;
  }
}

/// Ce que disent les rapports JSON des deux moitiés : un test compte s'il a réussi partout, et si aucune ne s'est arrêtée avant la fin.
class Outcome {
  final _seconds = <String, double>{};
  final _failed = <String>{};
  var _complete = true;

  void add(File report) {
    final suites = <int, String>{};
    final started = <int, String>{};
    var finished = false;
    var now = 0;
    // Les tests lancés ensemble se partagent un seul fil : chaque instant est réparti entre eux.
    void advance(int time) {
      for (final suite in started.values) {
        final share = (time - now) / 1000 / started.length;
        _seconds.update(suite, (sum) => sum + share, ifAbsent: () => share);
      }
      now = time;
    }

    for (final line
        in report.existsSync() ? report.readAsLinesSync() : const <String>[]) {
      final Object? event;
      try {
        event = jsonDecode(line);
      } on FormatException {
        continue;
      }
      switch (event) {
        case {
          'type': 'suite',
          'suite': {'id': final int id, 'path': final String path},
        }:
          suites[id] = path.substring(path.lastIndexOf('/test/') + 1);
        case {
          'type': 'testStart',
          'time': final int time,
          'test': {'id': final int id, 'suiteID': final int suite},
        }:
          advance(time);
          started[id] = suites[suite]!;
        case {
          'type': 'testDone',
          'time': final int time,
          'testID': final int id,
          'result': final String result,
        }:
          advance(time);
          final suite = started.remove(id)!;
          if (result != 'success') _failed.add(suite);
        case {'type': 'done', 'success': bool()}:
          finished = true;
      }
    }
    // Un test commencé sans fin, ou un rapport coupé : rien de sûr.
    _failed.addAll(started.values);
    if (!finished) _complete = false;
  }

  double? secondsOf(String test) =>
      _complete && !_failed.contains(test) ? _seconds[test] : null;
}
