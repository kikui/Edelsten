import 'dart:convert';

import 'package:edelsten/core/close_stones.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const calme = FeelingWord.calme;
  const joie = FeelingWord.joie;
  const courage = FeelingWord.courage;
  const sommeil = FeelingWord.sommeil;

  group('closeStones', () {
    late List<Stone> stones;
    setUp(() async {
      stones = await StoneRepository(bundle: FakeBundle(sampleCatalog))
          .getAllStones();
    });

    /// Les pierres proches du rubis, d'après `pierre → (personnes, mots)`.
    List<(String, String)> closeToRuby(
      Map<String, (int, Map<FeelingWord, int>)> trends, {
      int limit = 3,
    }) => [
      for (final close in closeStones('ruby', stones, {
        for (final MapEntry(:key, value: (people, words)) in trends.entries)
          key: StoneTrends(stoneId: key, people: people, words: words),
      }, limit: limit))
        (close.stone.id, close.words.map((word) => word.name).join(' ')),
    ];

    test('la plus proche d\'abord, avec les mots en commun', () {
      expect(
        closeToRuby({
          'ruby': (10, {calme: 8, joie: 4}),
          'quartz': (10, {calme: 5, courage: 2}),
          'emerald': (10, {joie: 4, calme: 7}),
          'obsidian': (10, {courage: 9}),
        }),
        [('emerald', 'calme joie'), ('quartz', 'calme')],
      );
    });

    test('compare des parts, pas des nombres de personnes', () {
      expect(
        closeToRuby({
          'ruby': (100, {calme: 80, joie: 40}),
          'quartz': (100, {calme: 80, joie: 90}),
          'emerald': (5, {calme: 4, joie: 2}),
        }).map((close) => close.$1),
        ['emerald', 'quartz'],
      );
    });

    test('un mot commun, mais noyé parmi d\'autres : pas proche', () {
      expect(
        closeToRuby({
          'ruby': (10, {calme: 2, joie: 9}),
          'quartz': (10, {calme: 9, courage: 9}),
        }),
        isEmpty,
      );
    });

    test('un mot choisi par une seule personne ne rapproche rien', () {
      expect(
        closeToRuby({
          'ruby': (1, {calme: 1}),
          'quartz': (5, {calme: 5}),
        }),
        isEmpty,
      );
      expect(
        closeToRuby({
          'ruby': (5, {calme: 5}),
          'quartz': (1, {calme: 1}),
        }),
        isEmpty,
      );
    });

    test('à égalité, par nom ; jamais plus que demandé, ni elle-même', () {
      const same = (4, {calme: 4, sommeil: 2});
      final trends = {
        for (final id in ['ruby', 'quartz', 'obsidian', 'emerald', 'amethyst'])
          id: same,
        // Retirée du catalogue depuis.
        'disparue': same,
      };
      expect(closeToRuby(trends).map((close) => close.$1), [
        'amethyst',
        'emerald',
        'obsidian',
      ]);
      expect(closeToRuby(trends, limit: 9), hasLength(4));
    });

    test('sans avis sur la pierre, aucune', () {
      expect(
        closeToRuby({
          'quartz': (4, {calme: 4}),
        }),
        isEmpty,
      );
    });
  });

  group('la fiche', () {
    late FlakyFeelings feelings;

    setUp(() {
      useMemoryStore();
      Map<String, Object> said(List<String> words, int votes) => {
        'author': 'Essai ${words.first}',
        'words': words,
        'date': '2026-05-02',
        'votes': votes,
      };
      feelings = FlakyFeelings(
        SampleFeelingRepository(
          bundle: FakeBundle(
            jsonEncode({
              'ruby': [
                said(['energie'], 3),
              ],
              'quartz': [
                said(['energie'], 1),
              ],
              'emerald': [
                said(['calme'], 1),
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

    Iterable<String> ids(FeelingsModel model) =>
        model.close.map((close) => close.stone.id);

    test('les montre sans lire les tendances une fois de plus', () async {
      final model = FeelingsModel();
      await model.load('ruby');
      expect(ids(model), ['quartz']);
      expect(feelings.trendReads, 1);
    });

    test('mon ressenti les change, une panne les garde', () async {
      final model = FeelingsModel();
      await model.load('obsidian');
      expect(model.close, isEmpty);
      // Seul à le dire : pas encore une tendance.
      await model.publish(author: 'Moi', words: {calme}, text: '');
      expect(model.close, isEmpty);

      await model.load('emerald');
      expect(model.close, isEmpty);
      await model.load('ruby');
      feelings.working = false;
      await model.toggleVote(model.feelings.first);
      expect(ids(model), ['quartz']);
    });
  });

  test('avec la communauté livrée, presque chaque fiche en propose', () async {
    useMemoryStore();
    final stones = await StoneRepository().getAllStones();
    final trends = await SampleFeelingRepository().getTrends();
    final alone = [
      for (final stone in stones)
        if (closeStones(stone.id, stones, trends).isEmpty) stone.id,
    ];
    expect(alone.length, lessThan(stones.length / 10), reason: '$alone');
  });
}
