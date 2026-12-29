import 'package:edelsten/core/repositories/note_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/viewmodels/notes_model.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';

void main() {
  setUp(useMemoryStore);

  Future<List<String>> texts() async => [
    for (final note in await NoteRepository().getNotes()) note.text,
  ];

  group('NoteRepository', () {
    test(
      'garde, modifie et supprime ; la dernière modifiée d\'abord',
      () async {
        final repository = NoteRepository();
        expect(await repository.getNotes(), isEmpty);
        await repository.save(text: 'Une\n« deux » 💎', stoneId: 'ruby');
        await Future<void>.delayed(const Duration(milliseconds: 2));
        await repository.save(text: 'Libre');
        expect(await texts(), ['Libre', 'Une\n« deux » 💎']);

        final first = (await repository.getNotes()).last;
        expect(first.stoneId, 'ruby');
        await Future<void>.delayed(const Duration(milliseconds: 2));
        await repository.save(id: first.id, text: 'Changée');
        expect(await texts(), ['Changée', 'Libre']);
        expect((await repository.getNotes()).first.stoneId, isNull);

        await repository.delete(first.id);
        expect(await texts(), ['Libre']);
      },
    );

    test(
      'des écritures rapprochées ou d\'un autre onglet se gardent',
      () async {
        final repository = NoteRepository();
        await Future.wait([
          for (var i = 0; i < 5; i++) repository.save(text: '$i'),
        ]);
        await NoteRepository().save(text: 'autre onglet');
        await repository.save(text: 'ici');
        final notes = await repository.getNotes();
        expect(notes, hasLength(7));
        expect(notes.map((note) => note.id).toSet(), hasLength(7));
      },
    );

    test('des notes illisibles ne sont pas écrasées', () async {
      final store = SharedPreferencesAsync();
      await store.setString(NoteRepository.notesKey, '[{"text"');
      final repository = NoteRepository();
      await expectLater(repository.getNotes(), throwsFormatException);
      await expectLater(repository.save(text: 'a'), throwsFormatException);
      expect(await store.getString(NoteRepository.notesKey), '[{"text"');

      // L'échec ne bloque pas l'écriture suivante.
      await store.setString(NoteRepository.notesKey, '[]');
      await repository.save(text: 'b');
      expect(await texts(), ['b']);
    });
  });

  group('NotesModel', () {
    late FlakyNotes notes;
    late FakeBundle catalog;

    setUp(() {
      notes = FlakyNotes();
      catalog = FakeBundle(sampleCatalog);
      setupLocator(
        stoneRepository: StoneRepository(bundle: catalog),
        noteRepository: notes,
      );
    });
    tearDown(() => locator.reset());

    test('ne montre que les notes de la pierre demandée', () async {
      await notes.save(text: 'rubis', stoneId: 'ruby');
      await notes.save(text: 'libre');
      final model = NotesModel();
      await model.load('ruby');
      expect(model.notes.single.text, 'rubis');
      expect(model.stoneOf('ruby')?.title, 'Rubis');
      await model.load();
      expect(model.notes, hasLength(2));
    });

    test('une panne se dit et ne change rien', () async {
      final model = NotesModel();
      await model.load();
      expect(await model.save(text: '  gardée \n'), isTrue);
      notes.working = false;
      expect(await model.save(text: 'perdue'), isFalse);
      expect(await model.delete(model.notes.single), isFalse);
      expect(model.notes.single.text, 'gardée');
      await model.load();
      expect(model.failed, isTrue);
      notes.working = true;
      await model.load();
      expect(model.failed, isFalse);
    });

    test('catalogue illisible : les notes se lisent quand même', () async {
      catalog.json = null;
      await notes.save(text: 'là', stoneId: 'ruby');
      final model = NotesModel();
      await model.load();
      expect(model.failed, isFalse);
      expect(model.notes.single.stoneId, 'ruby');
      expect(model.stoneOf('ruby'), isNull);
    });
  });
}
