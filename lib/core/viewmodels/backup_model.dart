import 'dart:typed_data';

import 'package:edelsten/core/models/backup.dart';
import 'package:edelsten/core/repositories/note_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/backup_files.dart';
import 'package:edelsten/core/services/favorites_service.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter/widgets.dart';

/// Sauver mes notes et mes favoris dans un fichier, et les y reprendre.
class BackupModel extends BaseModel {
  final NoteRepository _notes = locator<NoteRepository>();
  final UserRepository _users = locator<UserRepository>();
  final FavoritesService _favorites = locator<FavoritesService>();
  final BackupFiles _files = locator<BackupFiles>();

  /// Ce que cet appareil garde.
  Backup current = const Backup(notes: [], favorites: {});
  bool failed = false;

  /// Ce que la dernière action a donné, à montrer.
  String? message;

  Future<void> load() async {
    failed = false;
    setState(ViewState.busy);
    await _read();
    setState(ViewState.idle);
  }

  Future<void> _read() async {
    try {
      // Depuis le stockage : un autre onglet a pu changer les favoris.
      current = Backup(
        notes: await _notes.getNotes(),
        favorites: await _users.getFavorites(),
      );
      failed = false;
    } catch (_) {
      failed = true;
    }
  }

  Future<void> save({Rect? origin}) async {
    if (state == ViewState.busy) return;
    message = null;
    await load();
    // Tout, ou pas de fichier : il ferait croire que le reste est à l'abri.
    if (failed || current.isEmpty) return;
    final name =
        'edelsten-${DateTime.now().toIso8601String().substring(0, 10)}.json';
    try {
      if (await _files.save(name, current.encode(), origin: origin)) {
        message =
            'Fichier « $name » prêt : $contents. Vérifie qu’il est bien là où '
            'tu voulais le ranger.';
      }
    } catch (_) {
      message = 'Fichier non créé, réessaye.';
    }
    notifyListeners();
  }

  /// Ajoute ce que le fichier choisi a de plus, sans rien remplacer ni
  /// supprimer. Refait avec le même fichier, ne change plus rien.
  Future<void> restore() async {
    if (state == ViewState.busy) return;
    if (message != null) {
      message = null;
      notifyListeners();
    }
    // Pas « occupé » pendant le choix, dont on n'apprend pas toujours la fin.
    final Backup backup;
    try {
      final Uint8List? bytes = await _files.pick();
      if (bytes == null) return;
      backup = Backup.decode(bytes);
    } on BackupProblem catch (problem) {
      message = switch (problem) {
        BackupProblem.unreadable =>
          'Ce fichier n’est pas une sauvegarde d’Edelsten, ou il est abîmé. '
              'Rien n’a changé.',
        BackupProblem.tooRecent =>
          'Ce fichier vient d’une version plus récente d’Edelsten : mets '
              'l’appli à jour, puis réessaye. Rien n’a changé.',
      };
      notifyListeners();
      return;
    } catch (_) {
      message = 'Fichier impossible à lire. Rien n’a changé.';
      notifyListeners();
      return;
    }
    setState(ViewState.busy);
    try {
      final notes = await _notes.addMissing(backup.notes);
      final favorites = await _favorites.addAll(backup.favorites);
      message = _summary(notes.added, favorites, notes.conflicts);
    } catch (_) {
      message =
          'Tout n’a pas pu être repris. Réessaye avec le même fichier : rien '
          'ne sera en double.';
    }
    await _read();
    setState(ViewState.idle);
  }

  static String _summary(int notes, int favorites, int conflicts) {
    if (notes + favorites == 0) return 'Tout était déjà là : rien n’a changé.';
    final added = [
      if (notes > 0) _count(notes, 'note'),
      if (favorites > 0) _count(favorites, 'favori'),
    ].join(' et ');
    return [
      'Repris du fichier : $added.',
      if (conflicts > 0)
        '${_count(conflicts, 'note')} avec un autre texte ou une autre pierre '
            'ici : les deux versions sont gardées.',
    ].join(' ');
  }

  static String _count(int count, String word) =>
      '$count $word${count > 1 ? 's' : ''}';

  /// « 3 notes et 1 favori ».
  String get contents =>
      '${_count(current.notes.length, 'note')} et '
      '${_count(current.favorites.length, 'favori')}';
}
