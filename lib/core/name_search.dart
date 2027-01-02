import 'dart:math';

import 'package:edelsten/core/models/stone.dart';

const _plain = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', //
  'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', //
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', //
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ÿ': 'y', //
  'œ': 'oe', 'æ': 'ae',
};

final _accented = RegExp('[${_plain.keys.join()}]');
// Les accents tapés en deux caractères (lettre, puis accent).
final _combining = RegExp('[\u0300-\u036f]');
final _separators = RegExp(r'[^a-z0-9]+');

/// Un texte en minuscules, sans ses accents : « œil doré » → « oeil dore ».
String withoutAccents(String text) => text
    .replaceAll(_combining, '')
    .replaceAllMapped(_accented, (match) => _plain[match[0]]!);

/// « Œil-de-tigre » → « oeil de tigre » : ni accent, ni majuscule, ni tiret.
String searchKey(String text) =>
    withoutAccents(text.toLowerCase()).replaceAll(_separators, ' ').trim();

/// Ce qu'une recherche par nom a donné. [approximate] : aucun nom ne contient ce
/// qui est cherché, [stones] sont celles dont un nom s'en approche le plus.
typedef NameSearch = ({List<Stone> stones, bool approximate});

/// Les pierres dont un nom contient tous les mots cherchés ; à défaut, celles dont
/// le nom est le plus proche, pour une faute de frappe. Dans leur ordre, celles que
/// leur titre trouve d'abord : « rub » mène au rubis avant la cuprite (rubérite).
NameSearch searchByName(Iterable<Stone> stones, String query) {
  // Que des signes (« ? ») : aucun nom ne correspond, plutôt que tous.
  final key = searchKey(query);
  if (key.isEmpty) {
    final all = query.trim().isEmpty ? stones.toList() : const <Stone>[];
    return (stones: all, approximate: false);
  }
  final exact = [
    for (final stone in stones)
      if (_contains(stone.title, key)) stone,
    for (final stone in stones)
      if (!_contains(stone.title, key) &&
          stone.searchNames.any((name) => _contains(name, key)))
        stone,
  ];
  if (exact.isNotEmpty) return (stones: exact, approximate: false);
  final closest = _closest(stones, key);
  return (stones: closest, approximate: closest.isNotEmpty);
}

/// Vrai si un des noms de [stone] contient, à lui seul, tous les mots de [query].
bool hasName(Stone stone, String query) {
  final key = searchKey(query);
  return key.isNotEmpty &&
      [stone.title, ...stone.searchNames].any((name) => _contains(name, key));
}

/// L'autre nom par lequel [query] trouve [stone], à montrer avec elle ; null si
/// son titre suffit à comprendre.
String? otherNameFound(Stone stone, String query) {
  final key = searchKey(query);
  if (key.isEmpty || _contains(stone.title, key)) return null;
  final containing = stone.searchNames.where((name) => _contains(name, key));
  if (containing.isNotEmpty) {
    return containing.firstWhere(
      (name) => searchKey(name).startsWith(key),
      orElse: () => containing.first,
    );
  }
  String? found;
  var best = _distance(stone.title, key);
  for (final name in stone.searchNames) {
    final distance = _distance(name, key);
    if (distance != null && (best == null || distance < best)) {
      (found, best) = (name, distance);
    }
  }
  return found;
}

/// Au plus [limit] pierres à proposer pendant la frappe, parmi celles que
/// [where] garde : d'abord les titres qui commencent par le texte, puis ceux
/// dont un mot commence ainsi, puis les autres noms de même, puis le reste.
List<Stone> suggestByName(
  Iterable<Stone> stones,
  String query, {
  bool Function(Stone stone)? where,
  int limit = 5,
}) {
  final key = searchKey(query);
  if (key.isEmpty) return const [];
  final ranks = [for (var i = 0; i < 5; i++) <Stone>[]];
  for (final stone in searchByName(stones, query).stones) {
    if (where != null && !where(stone)) continue;
    final title = searchKey(stone.title);
    final others = stone.searchNames.map(searchKey);
    final rank = title.startsWith(key)
        ? 0
        : title.contains(' $key')
        ? 1
        : others.any((name) => name.startsWith(key))
        ? 2
        : others.any((name) => name.contains(' $key'))
        ? 3
        : 4;
    ranks[rank].add(stone);
  }
  final found = ranks.expand((stones) => stones).take(limit).toList();
  // Le nom est déjà écrit en entier : plus rien à compléter.
  final complete = found.length == 1 && searchKey(found.single.title) == key;
  return complete ? const [] : found;
}

bool _contains(String name, String key) =>
    key.split(' ').every(searchKey(name).contains);

List<Stone> _closest(Iterable<Stone> stones, String key) {
  // Par pierre, son titre et le plus proche de ses noms.
  final found = <({Stone stone, int? title, int best})>[];
  for (final stone in stones) {
    final title = _distance(stone.title, key);
    final distances = [
      ?title,
      for (final name in stone.searchNames) ?_distance(name, key),
    ];
    if (distances.isEmpty) continue;
    found.add((stone: stone, title: title, best: distances.reduce(min)));
  }
  if (found.isEmpty) return const [];
  final best = found.map((item) => item.best).reduce(min);
  return [
    for (final item in found)
      if (item.title == best) item.stone,
    for (final item in found)
      if (item.best == best && item.title != best) item.stone,
  ];
}

/// Combien de fautes séparent [key] du nom, ou null s'il y en a trop. Mot par mot
/// (« oeil tygre »), ou d'un seul tenant (« lapislazulli »).
int? _distance(String name, String key) {
  final words = searchKey(name).split(' ');
  final whole = _wordDistance(
    words.join(),
    key.replaceAll(' ', ''),
    finished: true,
  );
  var total = 0;
  for (final typed in key.split(' ')) {
    int? nearest;
    for (final word in words) {
      final distance = _wordDistance(word, typed);
      if (distance != null && (nearest == null || distance < nearest)) {
        nearest = distance;
      }
    }
    if (nearest == null) return whole;
    total += nearest;
  }
  return whole == null ? total : min(whole, total);
}

/// Un mot pas fini d'être tapé se compare au début de [word]. De un, deux ou
/// quatre sons, ou [finished], il se compare à un mot entier : il ressemblerait à
/// trop de débuts.
int? _wordDistance(String word, String typed, {bool finished = false}) {
  final sounds = _sounds(typed);
  // D'après ce qui est tapé : « vert » n'est pas « verre ».
  final allowed = switch (typed.length) {
    < 5 => 0,
    < 9 => 1,
    _ => 2,
  };
  final distance = _edits(
    _sounds(word),
    sounds,
    beginning: !finished && (sounds.length == 3 || sounds.length > 4),
  );
  return distance > allowed ? null : distance;
}

final _doubled = RegExp(r'(.)\1+');

/// À peu près comme on l'entend, pour que les fautes les plus courantes ne
/// comptent pas : « malakite » et « malachite », « safir » et « saphir ».
String _sounds(String word) => word
    .replaceAll('ph', 'f')
    .replaceAll('qu', 'k')
    .replaceAll('ch', 'k')
    .replaceAll('h', '')
    .replaceAll('y', 'i')
    .replaceAll(RegExp('c(?=[ei])'), 's')
    .replaceAll(RegExp('[cq]'), 'k')
    .replaceAll('z', 's')
    .replaceAllMapped(_doubled, (match) => match[1]!);

/// Les lettres à ajouter, retirer, changer ou échanger avec leur voisine pour
/// passer de [typed] à [word], ou à son [beginning] le plus proche.
int _edits(String word, String typed, {required bool beginning}) {
  var before = <int>[];
  var above = [for (var j = 0; j <= word.length; j++) j];
  for (var i = 1; i <= typed.length; i++) {
    final row = [i];
    for (var j = 1; j <= word.length; j++) {
      final same = typed[i - 1] == word[j - 1];
      var edits = min(
        above[j - 1] + (same ? 0 : 1),
        min(above[j], row[j - 1]) + 1,
      );
      if (i > 1 &&
          j > 1 &&
          typed[i - 1] == word[j - 2] &&
          typed[i - 2] == word[j - 1]) {
        edits = min(edits, before[j - 2] + 1);
      }
      row.add(edits);
    }
    before = above;
    above = row;
  }
  return beginning ? above.reduce(min) : above.last;
}
