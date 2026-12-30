import 'dart:convert';

import 'package:edelsten/core/models/note.dart';

/// Pourquoi un fichier ne peut pas être repris.
enum BackupProblem implements Exception {
  /// Un autre fichier, ou un fichier abîmé.
  unreadable,

  /// Écrit par une version plus récente de l'appli.
  tooRecent,
}

/// Mes notes et mes favoris, tels qu'écrits dans un fichier.
///
/// Des fichiers existent chez les gens : ne plus renommer un champ. Changer
/// leur sens demande une nouvelle [version], et de savoir encore lire les
/// anciennes.
class Backup {
  const Backup({required this.notes, required this.favorites});

  static const int version = 1;
  static const String _app = 'edelsten';

  final List<Note> notes;

  /// Identifiants des pierres favorites.
  final Set<String> favorites;

  bool get isEmpty => notes.isEmpty && favorites.isEmpty;

  String encode() => const JsonEncoder.withIndent('  ').convert({
    'app': _app,
    'version': version,
    'notes': [
      for (final note in notes)
        // L'heure universelle : l'autre appareil peut être ailleurs.
        {...note.toMap(), 'updated': note.updated.toUtc().toIso8601String()},
    ],
    'favorites': favorites.toList(),
  });

  /// Tout ou rien : un fichier douteux lance un [BackupProblem], pour ne jamais
  /// en reprendre la moitié sans le dire.
  static Backup decode(List<int> bytes) {
    try {
      final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (data['app'] != _app) throw BackupProblem.unreadable;
      if (data['version'] as int > version) throw BackupProblem.tooRecent;
      return Backup(
        notes: [
          for (final json in data['notes'] as List)
            _local(Note.fromMap(json as Map<String, dynamic>)),
        ],
        favorites: {for (final id in data['favorites'] as List) id as String},
      );
    } on BackupProblem {
      rethrow;
    } catch (_) {
      // Ni JSON, ni texte, ou un champ absent ou d'un autre type.
      throw BackupProblem.unreadable;
    }
  }

  static Note _local(Note note) => Note(
    id: note.id,
    text: note.text,
    updated: note.updated.toLocal(),
    stoneId: note.stoneId,
  );
}
