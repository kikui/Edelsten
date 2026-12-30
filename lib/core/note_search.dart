import 'package:edelsten/core/models/note.dart';
import 'package:edelsten/core/name_search.dart';

/// Vrai si tous les mots cherchés sont dans le texte de [note] ou dans le nom
/// de sa pierre, sans tenir compte des accents ni des majuscules.
bool noteMatches(Note note, String query, {String? stoneTitle}) {
  final key = searchKey(query);
  // Que des signes (« ? ») : rien ne correspond, plutôt que tout.
  if (key.isEmpty) return query.trim().isEmpty;
  final found = searchKey('${note.text} ${stoneTitle ?? ''}');
  return key.split(' ').every(found.contains);
}

/// Ce qu'une carte montre d'une note trouvée : le texte entier, ou, si le
/// premier mot cherché est trop loin pour s'y voir, la suite à partir de lui.
String noteExcerpt(String text, String query) {
  final key = searchKey(query);
  if (key.isEmpty) return text;
  final words = key.split(' ');
  final starts = <int>[];
  for (final token in RegExp(r'\S+').allMatches(text)) {
    starts.add(token.start);
    if (!words.any(searchKey(token[0]!).contains)) continue;
    final before = text.substring(0, token.start);
    if (before.length <= 80 && '\n'.allMatches(before).length < 3) return text;
    // Quelques mots d'avant, de la même ligne, pour comprendre la phrase.
    final line = before.lastIndexOf('\n') + 1;
    final start = starts.firstWhere(
      (start) => start >= line && start >= token.start - 40,
    );
    return '… ${text.substring(start)}';
  }
  return text;
}
