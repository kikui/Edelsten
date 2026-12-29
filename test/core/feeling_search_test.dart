import 'dart:convert';

import 'package:edelsten/core/models/feeling_word.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> said(List<String> words, int votes) => {
    'author': '$words $votes',
    'words': words,
    'date': '2026-01-01',
    'votes': votes,
  };

  late FlakyFeelings feelings;

  setUp(() {
    useMemoryStore();
    feelings = FlakyFeelings(
      SampleFeelingRepository(
        bundle: FakeBundle(
          jsonEncode({
            // 5 sur 5.
            'quartz': [
              said(['calme'], 4),
            ],
            // 5 sur 8 : autant de monde, un accord moins net.
            'amethyst': [
              said(['calme'], 4),
              said(['joie'], 2),
            ],
            // 9 sur 9, et une seule personne pour la joie ailleurs.
            'ruby': [
              said(['calme', 'courage'], 8),
            ],
            'emerald': [
              said(['sommeil'], 0),
            ],
            // Une pierre qui a quitté le catalogue.
            'disparue': [
              said(['calme'], 40),
            ],
          }),
        ),
      ),
    );
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
    );
  });
  tearDown(() => locator.reset());

  List<String> ids(FeelingSearchModel model) => [
    for (final result in model.results) result.stone.id,
  ];

  test('le plus de personnes d\'abord, puis l\'accord le plus net', () async {
    final model = locator<FeelingSearchModel>();
    await model.load();
    expect(model.results, isEmpty);

    model.toggle(FeelingWord.calme);
    expect(ids(model), ['ruby', 'quartz', 'amethyst']);
    expect(model.results.last.trend.people, 5);
    expect(model.results.last.people, 8);
  });

  test('un mot choisi par une seule personne se trouve aussi', () async {
    final model = locator<FeelingSearchModel>();
    await model.load();
    model.toggle(FeelingWord.sommeil);
    expect(ids(model), ['emerald']);
    model.toggle(FeelingWord.ancrage);
    expect(model.results, isEmpty);
    model.toggle(FeelingWord.ancrage);
    expect(model.word, isNull);
  });

  test('mes ressentis comptent après relecture', () async {
    final model = locator<FeelingSearchModel>();
    await model.load();
    model.toggle(FeelingWord.sommeil);
    await feelings.publish(
      stoneId: 'obsidian',
      author: 'Essai',
      words: {FeelingWord.sommeil},
    );
    await model.refresh();
    expect(ids(model), ['emerald', 'obsidian']);
  });

  test(
    'en panne : signalé, puis réessayé ; une relecture ratée ne vide rien',
    () async {
      final model = locator<FeelingSearchModel>();
      feelings.working = false;
      await model.load();
      expect(model.failed, isTrue);

      feelings.working = true;
      await model.load();
      expect(model.failed, isFalse);
      model.toggle(FeelingWord.calme);
      feelings.working = false;
      await model.refresh();
      expect(model.failed, isFalse);
      expect(model.results, hasLength(3));
    },
  );
}
