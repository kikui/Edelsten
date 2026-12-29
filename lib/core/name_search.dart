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

/// Les pierres dont le nom contient tous les mots cherchés, dans leur ordre.
List<Stone> searchByName(Iterable<Stone> stones, String query) {
  // Que des signes (« ? ») : aucun nom ne correspond, plutôt que tous.
  final key = searchKey(query);
  if (key.isEmpty) return query.trim().isEmpty ? stones.toList() : const [];
  final words = key.split(' ');
  return [
    for (final stone in stones)
      if (words.every(searchKey(stone.title).contains)) stone,
  ];
}

/// Au plus [limit] pierres à proposer pendant la frappe : d'abord les noms qui
/// commencent par le texte, puis ceux dont un mot commence ainsi, puis le reste.
List<Stone> suggestByName(
  Iterable<Stone> stones,
  String query, {
  int limit = 5,
}) {
  final key = searchKey(query);
  if (key.isEmpty) return const [];
  final ranks = [<Stone>[], <Stone>[], <Stone>[]];
  for (final stone in searchByName(stones, query)) {
    final title = searchKey(stone.title);
    final rank = title.startsWith(key)
        ? 0
        : title.contains(' $key')
        ? 1
        : 2;
    ranks[rank].add(stone);
  }
  final found = ranks.expand((stones) => stones).take(limit).toList();
  // Le nom est déjà écrit en entier : plus rien à compléter.
  final complete = found.length == 1 && searchKey(found.single.title) == key;
  return complete ? const [] : found;
}
