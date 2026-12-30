import 'dart:convert';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/note_repository.dart';
import 'package:edelsten/core/services/backup_files.dart';
import 'package:edelsten/core/services/favorites_service.dart';
import 'package:edelsten/core/viewmodels/backup_model.dart';
import 'package:edelsten/locator.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import '../support/fake_data.dart';

class FakePicker extends FileSelectorPlatform {
  XFile? file;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => file;
}

class HugeFile extends Fake implements XFile {
  @override
  Future<int> length() async => BackupFiles.maxBytes + 1;
}

class FakeSheet extends SharePlatform {
  ShareParams? shared;
  ShareResult result = const ShareResult('ok', ShareResultStatus.success);

  @override
  Future<ShareResult> share(ShareParams params) async {
    shared = params;
    return result;
  }
}

void main() {
  Note note(String id, String text, {String? stoneId}) => Note(
    id: id,
    text: text,
    updated: DateTime(2026, 12, 5, 8, 30),
    stoneId: stoneId,
  );

  group('le fichier', () {
    test('rend tout ce qu\'on y a mis', () {
      final backup = Backup(
        notes: [
          note('1', 'Une\n« deux » 💎', stoneId: 'ruby'),
          note('2', 'Libre'),
        ],
        favorites: {'ruby', 'emerald'},
      );
      final read = Backup.decode(utf8.encode(backup.encode()));
      expect(
        [for (final note in read.notes) note.toMap()],
        [for (final note in backup.notes) note.toMap()],
      );
      expect(read.notes.first.updated.isUtc, isFalse);
      expect(read.favorites, backup.favorites);
      // L'heure écrite ne dépend pas du fuseau de l'appareil.
      expect(backup.encode(), contains(RegExp(r'"updated": "[^"]+Z"')));
    });

    test('un fichier de la version 1 se lira toujours', () {
      final read = Backup.decode(
        utf8.encode(
          '{"app":"edelsten","version":1,"notes":[{"id":"1","text":"a",'
          '"updated":"2026-12-05T08:30:00.000Z","stoneId":"ruby"}],'
          '"favorites":["ruby"]}',
        ),
      );
      expect(read.notes.single.stoneId, 'ruby');
      expect(
        read.notes.single.updated.toUtc(),
        DateTime.utc(2026, 12, 5, 8, 30),
      );
      expect(read.favorites, {'ruby'});
    });

    test('un autre fichier, abîmé ou trop récent, est refusé', () {
      final good = Backup(notes: [note('1', 'a')], favorites: const {'ruby'});
      final cut = utf8.encode(good.encode());
      for (final bytes in [
        <int>[],
        [0xff, 0xd8, 0xff, 0xe0],
        utf8.encode('Bonjour'),
        utf8.encode('[]'),
        utf8.encode('{"notes":[],"favorites":[]}'),
        utf8.encode('{"app":"edelsten","version":1,"notes":[]}'),
        utf8.encode(
          '{"app":"edelsten","version":1,"notes":[{"id":1}],"favorites":[]}',
        ),
        cut.sublist(0, cut.length ~/ 2),
      ]) {
        expect(() => Backup.decode(bytes), throwsA(BackupProblem.unreadable));
      }
      expect(
        () => Backup.decode(utf8.encode('{"app":"edelsten","version":2}')),
        throwsA(BackupProblem.tooRecent),
      );
    });
  });

  group('reprendre', () {
    setUp(useMemoryStore);

    test('ajoute les notes qui manquent, garde les deux versions', () async {
      final here = NoteRepository();
      await here.save(text: 'ici');
      final mine = (await here.getNotes()).single;
      final others = [
        note(mine.id, 'là-bas'),
        note('9', 'nouvelle', stoneId: 'ruby'),
        note('8', 'ici'),
      ];
      final first = await here.addMissing(others);
      expect(first, (added: 2, conflicts: 1));
      final notes = await here.getNotes();
      expect(notes.map((note) => note.text), {'ici', 'là-bas', 'nouvelle'});
      expect(notes.map((note) => note.id).toSet(), hasLength(3));
      expect(
        notes.firstWhere((note) => note.id == mine.id).toMap(),
        mine.toMap(),
      );
      expect(notes.last.updated, DateTime(2026, 12, 5, 8, 30));

      // Le même fichier, une deuxième fois.
      expect(await here.addMissing(others), (added: 0, conflicts: 0));
      expect(await here.getNotes(), hasLength(3));
    });

    test('réunit les favoris, même ceux d\'un autre onglet', () async {
      final users = FlakyUsers({'ruby'});
      setupLocator(userRepository: users);
      addTearDown(locator.reset);
      final favorites = FavoritesService();
      await favorites.load();
      users.saved = {'ruby', 'opal'};
      expect(await favorites.addAll({'ruby', 'emerald'}), 1);
      expect(users.saved, {'ruby', 'opal', 'emerald'});
      expect(favorites.contains('emerald'), isTrue);

      users.canWrite = false;
      await expectLater(favorites.addAll({'jade'}), throwsStateError);
      expect(favorites.contains('jade'), isFalse);
    });

    test('favoris illisibles : rien n\'est écrasé', () async {
      final users = FlakyUsers({'ruby'})..canRead = false;
      setupLocator(userRepository: users);
      addTearDown(locator.reset);
      await expectLater(FavoritesService().addAll({'jade'}), throwsStateError);
      expect(users.saved, {'ruby'});
    });

    test('une panne au milieu se rattrape avec le même fichier', () async {
      final users = FlakyUsers({})..canWrite = false;
      final files = FakeBackupFiles()
        ..content = Backup(
          notes: [note('1', 'a')],
          favorites: const {'ruby'},
        ).encode();
      setupLocator(userRepository: users, backupFiles: files);
      addTearDown(locator.reset);
      final model = BackupModel();
      await model.load();
      await model.restore();
      expect(model.message, contains('Tout n’a pas pu être repris'));
      users.canWrite = true;
      await model.restore();
      expect(model.message, 'Repris du fichier : 1 favori.');
      expect(model.current.notes, hasLength(1));
      expect(users.saved, {'ruby'});
    });

    test('un choix sans réponse ne bloque pas la page', () async {
      setupLocator(backupFiles: NeverPicked());
      addTearDown(locator.reset);
      final model = BackupModel();
      await model.load();
      model.restore();
      await NoteRepository().save(text: 'a');
      await model.save();
      expect(model.message, contains('1 note et 0 favori'));
    });
  });

  group('BackupFiles', () {
    final picker = FakePicker();
    final sheet = FakeSheet();
    setUp(() {
      FileSelectorPlatform.instance = picker..file = null;
      SharePlatform.instance = sheet;
    });

    test('ouvre le menu du téléphone avec le fichier', () async {
      final files = BackupFiles();
      expect(await files.save('edelsten.json', '« é »'), isTrue);
      expect(sheet.shared!.fileNameOverrides, ['edelsten.json']);
      final file = sheet.shared!.files!.single;
      expect(await file.readAsString(), '« é »');
      sheet.result = const ShareResult('', ShareResultStatus.dismissed);
      expect(await files.save('edelsten.json', ''), isFalse);
    });

    test('lit le fichier choisi, sauf s\'il est énorme', () async {
      final files = BackupFiles();
      expect(await files.pick(), isNull);
      picker.file = XFile.fromData(Uint8List.fromList([1, 2]), length: 2);
      expect(await files.pick(), [1, 2]);
      picker.file = HugeFile();
      await expectLater(files.pick(), throwsA(BackupProblem.unreadable));
    });
  });
}
