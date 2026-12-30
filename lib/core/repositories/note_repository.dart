import 'dart:convert';

import 'package:edelsten/core/models/note.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mes notes, sur l'appareil seulement.
///
/// Rien n'est gardé en mémoire : chaque écriture repart de ce qui est
/// enregistré, pour ne pas effacer une note prise dans un autre onglet. Des
/// notes illisibles ne sont donc jamais écrasées non plus.
class NoteRepository {
  static const String notesKey = 'notes';

  late final SharedPreferencesAsync _store = SharedPreferencesAsync();
  Future<void>? _lastWrite;

  /// La dernière modifiée d'abord.
  Future<List<Note>> getNotes() async {
    final json = jsonDecode(await _store.getString(notesKey) ?? '[]') as List;
    return [for (final note in json) Note.fromMap(note as Map<String, dynamic>)]
      ..sort((a, b) => b.updated.compareTo(a.updated));
  }

  /// Crée une note, ou remplace celle qui porte [id].
  Future<void> save({String? id, required String text, String? stoneId}) =>
      _change((notes) {
        final now = DateTime.now();
        notes.removeWhere((note) => note.id == id);
        notes.add(
          Note(
            id: id ?? _newId(now, notes),
            text: text,
            updated: now,
            stoneId: stoneId,
          ),
        );
      });

  Future<void> delete(String id) =>
      _change((notes) => notes.removeWhere((note) => note.id == id));

  /// Ajoute les notes d'un autre appareil qui manquent ici, sans toucher à
  /// celles qui y sont. [added] : combien ; [conflicts] : combien, parmi elles,
  /// existaient avec un autre contenu, et sont donc là en deux versions.
  Future<({int added, int conflicts})> addMissing(List<Note> others) async {
    var added = 0;
    var conflicts = 0;
    await _change((notes) {
      // Comparées par contenu : une version gardée en double a changé d'`id`,
      // et reprendre deux fois le même fichier ne doit rien ajouter.
      final known = {for (final note in notes) (note.text, note.stoneId)};
      for (final other in others) {
        if (known.contains((other.text, other.stoneId))) continue;
        final conflict = notes.any((note) => note.id == other.id);
        notes.add(
          Note(
            id: conflict ? _newId(DateTime.now(), notes) : other.id,
            text: other.text,
            updated: other.updated,
            stoneId: other.stoneId,
          ),
        );
        added++;
        if (conflict) conflicts++;
      }
    });
    return (added: added, conflicts: conflicts);
  }

  /// Une écriture à la fois : deux changements rapprochés se suivent.
  Future<void> _change(void Function(List<Note> notes) change) {
    final previous = _lastWrite;
    Future<void> run() async {
      if (previous != null) await previous;
      final notes = await getNotes();
      change(notes);
      await _store.setString(
        notesKey,
        jsonEncode([for (final note in notes) note.toMap()]),
      );
    }

    final write = run();
    // Un échec ne bloque pas les écritures suivantes.
    _lastWrite = write.then((_) {}, onError: (_) {});
    return write;
  }

  static String _newId(DateTime now, List<Note> notes) {
    var number = now.microsecondsSinceEpoch;
    while (notes.any((note) => note.id == '$number')) {
      number++;
    }
    return '$number';
  }
}
