import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/note_search.dart';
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

  group('chercher', () {
    bool found(String query, {String text = 'Été à l’île', String? stone}) =>
        searchNotes(
          [Note(id: '1', text: text, updated: DateTime(2026), stoneId: stone)],
          query,
          stones: [if (stone != null) Stone(id: stone, title: stone)],
        ).notes.isNotEmpty;

    test('un mot du texte ou le nom de la pierre, sans accent', () {
      expect(found('ete'), isTrue);
      expect(found('ÎLE'), isTrue);
      expect(found('E\u0301te\u0301'), isTrue);
      expect(found('ete', text: 'E\u0301te\u0301'), isTrue);
      expect(found('oeil', stone: 'Œil-de-tigre'), isTrue);
      // Tous les mots, où qu'ils soient et dans n'importe quel ordre.
      expect(found('tigre été', stone: 'Œil-de-tigre'), isTrue);
      expect(found('tigre hiver', stone: 'Œil-de-tigre'), isFalse);
      expect(found('tigre'), isFalse);
      expect(found('  '), isTrue);
      expect(found('?'), isFalse);
    });

    group('un autre nom de la pierre, une faute de frappe', () {
      const stones = [
        Stone(id: 'garnet', title: 'Grenat'),
        Stone(id: 'granite', title: 'Granate'),
        Stone(id: 'tiger', title: 'Œil-de-tigre'),
        Stone(
          id: 'schorl',
          title: 'Tourmaline noire',
          otherNames: ['Schorl', 'Aphrizite'],
        ),
      ];
      Note note(String text, [String? stoneId]) =>
          Note(id: text, text: text, updated: DateTime(2026), stoneId: stoneId);
      final notes = [
        note('Portée au réveil', 'schorl'),
        note('Sur mon bureau', 'granite'),
        note('Un œil ouvert', 'tiger'),
        note('Sans pierre'),
      ];
      void expectFound(
        String query,
        List<String> texts, {
        bool approximate = false,
        String? otherName,
      }) {
        final search = searchNotes(notes, query, stones: stones);
        expect(
          [for (final found in search.notes) found.note.text],
          texts,
          reason: query,
        );
        expect(search.approximate, approximate, reason: query);
        for (final found in search.notes) {
          expect(found.otherName, otherName, reason: query);
        }
      }

      test('par un autre nom, qui se montre', () {
        expectFound('schorl', ['Portée au réveil'], otherName: 'Schorl');
        expectFound('SCHO', ['Portée au réveil'], otherName: 'Schorl');
        expectFound('reveil schorl', ['Portée au réveil'], otherName: 'Schorl');
        expectFound('tourmaline', ['Portée au réveil']);
        // Un mot de chaque nom : ce n'est le nom de rien.
        expectFound('noire schorl', []);
      });

      test('malgré une faute, à défaut de mieux', () {
        expectFound(
          'shorl',
          ['Portée au réveil'],
          approximate: true,
          otherName: 'Schorl',
        );
        expectFound(
          'shorl réveil',
          ['Portée au réveil'],
          approximate: true,
          otherName: 'Schorl',
        );
        expectFound('tourmalline', ['Portée au réveil'], approximate: true);
        // « œil » est aussi dans le texte.
        expectFound('oeil de tygre', ['Un œil ouvert'], approximate: true);
        expectFound('shorl hiver', []);
        // Écrit tel quel dans une note : rien d'approchant.
        final search = searchNotes(
          [...notes, note('Lu : shorl')],
          'shorl',
          stones: stones,
        );
        expect(search.notes.single.note.text, 'Lu : shorl');
        expect(search.approximate, isFalse);
      });

      test('le nom exact d\'une autre pierre n\'est pas une faute', () {
        expectFound('grenat', []);
      });
    });

    test('un mot trop loin pour se voir : l\'extrait commence près de lui', () {
      final far = '${'début ' * 30}posée près du lit, un rêve bleu et la suite';
      expect(noteExcerpt(far, 'reve'), startsWith('… '));
      expect(noteExcerpt(far, 'reve'), endsWith('un rêve bleu et la suite'));
      expect(noteExcerpt(far, 'reve').length, lessThan(80));
      expect(noteExcerpt('a\nb\nc\nd\nle rêve', 'reve'), '… le rêve');
      // Visible dès le début, ou absent du texte (nom de la pierre).
      expect(noteExcerpt(far, 'debut'), far);
      expect(noteExcerpt(far, 'rubis'), far);
      expect(noteExcerpt(far, ''), far);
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

    test('cherche par texte ou par pierre, sans rien relire', () async {
      await notes.save(text: 'Posée au réveil', stoneId: 'emerald');
      await notes.save(text: 'Comme une émeraude', stoneId: 'ruby');
      final model = NotesModel();
      await model.load();
      notes.working = false;
      List<String> shown() => [
        for (final found in model.found.notes) found.note.text,
      ];
      expect(model.canSearch, isTrue);
      expect(shown(), hasLength(2));
      model.search.text = 'emeraude';
      expect(shown(), hasLength(2));
      model.search.text = 'REVEIL';
      expect(shown(), ['Posée au réveil']);
      model.search.text = 'corindon';
      expect(shown(), ['Comme une émeraude']);
      model.search.text = 'agate';
      expect(shown(), isEmpty);
      expect(model.notes, hasLength(2));

      // Sur une pierre, son nom seul ne trouve pas tout.
      notes.working = true;
      await model.load('emerald');
      for (final name in ['emeraude', 'emerode']) {
        model.search.text = name;
        expect(shown(), isEmpty);
      }
      model.dispose();
    });

    test('une note enregistrée se voit toujours', () async {
      await notes.save(text: 'rêve bleu');
      await notes.save(text: 'rêve rouge');
      final model = NotesModel();
      await model.load();
      model.search.text = 'reve';
      await model.save(text: 'un autre rêve');
      expect(model.search.text, 'reve');
      final blue = model.notes.firstWhere((note) => note.text == 'rêve bleu');
      await model.save(note: blue, text: 'plus rien');
      expect(model.search.text, isEmpty);
      model.search.text = 'reve';
      await model.save(text: 'neuve');
      expect(model.search.text, isEmpty);
      expect(model.found.notes, hasLength(4));
      model.dispose();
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
