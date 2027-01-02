import 'package:edelsten/core/models/note.dart';
import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/name_search.dart';

/// Une note trouvée. [otherName] : l'autre nom de sa pierre qui l'a fait trouver,
/// à montrer avec elle ; null si son texte ou le titre de la pierre suffit.
typedef FoundNote = ({Note note, String? otherName});

/// Ce qu'une recherche a donné. [approximate] : aucune note ne contient ce qui est
/// cherché, [notes] sont celles dont la pierre a un nom proche.
typedef NoteSearch = ({List<FoundNote> notes, bool approximate});

/// Les notes où chaque mot cherché est dans le texte ou dans un même nom de la
/// pierre liée ; à défaut, celles où les mots absents du texte ressemblent à ce nom,
/// pour une faute de frappe. [stones] : tout le catalogue ; vide, seul le texte
/// compte.
NoteSearch searchNotes(
  List<Note> notes,
  String query, {
  List<Stone> stones = const [],
}) {
  final key = searchKey(query);
  if (key.isEmpty) {
    // Que des signes (« ? ») : rien ne correspond, plutôt que tout.
    final all = query.trim().isEmpty ? notes : const <Note>[];
    return (
      notes: [for (final note in all) (note: note, otherName: null)],
      approximate: false,
    );
  }
  final byId = {for (final stone in stones) stone.id: stone};
  final words = key.split(' ');
  final exact = <FoundNote>[];
  final others = <({Note note, Stone stone, String missing})>[];
  for (final note in notes) {
    final text = searchKey(note.text);
    final missing = words.where((word) => !text.contains(word)).join(' ');
    final stone = byId[note.stoneId];
    if (missing.isEmpty) {
      exact.add((note: note, otherName: null));
    } else if (stone != null && hasName(stone, missing)) {
      exact.add((note: note, otherName: otherNameFound(stone, missing)));
    } else if (stone != null) {
      others.add((note: note, stone: stone, missing: missing));
    }
  }
  if (exact.isNotEmpty) return (notes: exact, approximate: false);

  // Parmi tout le catalogue, pas les seules pierres des notes : « grenat » est le
  // nom d'une autre pierre, pas une faute dans celui d'une pierre notée.
  final searches = <String, Set<String>>{};
  Set<String> closeTo(String name) => searches.putIfAbsent(name, () {
    final search = searchByName(stones, name);
    return {
      if (search.approximate)
        for (final stone in search.stones) stone.id,
    };
  });
  final close = <FoundNote>[
    for (final (:note, :stone, :missing) in others)
      // Le nom entier aussi : un de ses mots peut être dans le texte.
      for (final name in {missing, key})
        if (closeTo(name).contains(stone.id))
          (note: note, otherName: otherNameFound(stone, name)),
  ];
  final seen = <Note>{};
  close.retainWhere((found) => seen.add(found.note));
  return (notes: close, approximate: close.isNotEmpty);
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
