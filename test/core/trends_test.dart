import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Feeling feeling(
    List<FeelingWord> words, {
    int votes = 0,
    bool voted = false,
    bool mine = false,
    List<Chakra> chakras = const [],
  }) => Feeling(
    id: '$words$mine',
    stoneId: 'ruby',
    author: 'Essai',
    words: words,
    chakras: chakras,
    date: DateTime(2026),
    votes: votes,
    voted: voted,
    mine: mine,
  );

  Map<FeelingWord, int> counts(StoneTrends trends) => {
    for (final trend in trends.words) trend.word: trend.people,
  };

  group('StoneTrends', () {
    test('compte les auteurs et les votants, le plus partagé d\'abord', () {
      final trends = StoneTrends.count('ruby', [
        feeling([FeelingWord.calme], votes: 3),
        feeling([FeelingWord.calme, FeelingWord.joie], votes: 7),
        feeling([FeelingWord.courage]),
      ]);
      expect(trends.people, 13);
      expect(trends.words, [
        (word: FeelingWord.calme, people: 12),
        (word: FeelingWord.joie, people: 8),
        (word: FeelingWord.courage, people: 1),
      ]);
      expect(trends.shared.map((trend) => trend.word), [
        FeelingWord.calme,
        FeelingWord.joie,
      ]);
    });

    test('je compte une fois, même en écrivant et en votant partout', () {
      final trends = StoneTrends.count('ruby', [
        feeling([FeelingWord.calme], votes: 2, mine: true),
        feeling([FeelingWord.calme, FeelingWord.joie], votes: 1, voted: true),
        feeling([FeelingWord.joie], votes: 5, voted: true),
      ]);
      // 2 votants du mien, 1 auteur, 1 auteur et 4 votants, et moi.
      expect(trends.people, 9);
      expect(counts(trends), {FeelingWord.calme: 4, FeelingWord.joie: 7});
    });

    test('les chakras comptent de même, sans compter ceux qui se taisent', () {
      final trends = StoneTrends.count('ruby', [
        feeling([FeelingWord.calme], votes: 4),
        feeling([FeelingWord.joie], votes: 2, chakras: [Chakra.coeur]),
        feeling(
          [FeelingWord.joie],
          voted: true,
          votes: 1,
          chakras: [Chakra.racine, Chakra.coeur],
        ),
        feeling([FeelingWord.calme], mine: true, chakras: [Chakra.coeur]),
        feeling([FeelingWord.calme], chakras: [Chakra.gorge]),
      ]);
      expect(trends.people, 11);
      expect(trends.chakras, [
        (chakra: Chakra.coeur, people: 5),
        (chakra: Chakra.racine, people: 2),
        (chakra: Chakra.gorge, people: 1),
      ]);
      expect(trends.sharedChakras, hasLength(2));
    });

    test('sans ressenti, personne', () {
      final trends = StoneTrends.count('ruby', []);
      expect(trends.people, 0);
      expect(trends.words, isEmpty);
    });
  });

  group('écrans', () {
    late FlakyFeelings feelings;

    setUp(() {
      useMemoryStore();
      feelings = FlakyFeelings(
        SampleFeelingRepository(bundle: FakeBundle(sampleFeelings)),
      );
      setupLocator(
        stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
        feelingRepository: feelings,
      );
    });
    tearDown(() => locator.reset());

    test('la fiche suit mes votes et mon ressenti', () async {
      final model = FeelingsModel();
      await model.load('ruby');
      expect(model.trends!.people, 10);
      expect(counts(model.trends!)[FeelingWord.joie], 2);

      await model.toggleVote(model.feelings.last);
      expect(model.trends!.people, 11);
      expect(counts(model.trends!)[FeelingWord.joie], 3);

      await model.publish(author: 'Essai', words: {FeelingWord.joie}, text: '');
      expect(model.trends!.people, 11);
      expect(counts(model.trends!)[FeelingWord.joie], 3);

      await model.toggleVote(model.feelings.last);
      await model.delete(model.feelings.first);
      expect(model.trends!.people, 10);
    });

    test('un vote raté ne change pas les tendances', () async {
      final model = FeelingsModel();
      await model.load('ruby');
      feelings.working = false;
      expect(await model.toggleVote(model.feelings.first), isFalse);
      expect(model.trends!.people, 10);
    });

    test('l\'accueil classe les pierres et ignore les mots isolés', () async {
      final model = HomeModel();
      await model.load();
      expect(model.trends.map((t) => (t.stone.id, t.trend.word, t.people)), [
        ('ruby', FeelingWord.energie, 10),
      ]);
      // Seule à le dire, puis une pierre inconnue du catalogue : rien.
      for (final stoneId in ['quartz', 'disparue']) {
        await feelings.publish(
          stoneId: stoneId,
          author: 'Essai',
          words: {FeelingWord.calme},
        );
      }
      await model.refresh();
      expect(model.trends, hasLength(1));
    });

    test('un rafraîchissement raté garde les tendances', () async {
      final model = HomeModel();
      await model.load();
      feelings.working = false;
      await model.refresh();
      expect(model.failed, isFalse);
      expect(model.trends, hasLength(1));
      await model.load();
      expect(model.failed, isTrue);
    });
  });

  test('la communauté livrée remplit l\'accueil et chaque fiche', () async {
    useMemoryStore();
    setupLocator();
    addTearDown(locator.reset);
    final trends = await SampleFeelingRepository().getTrends();
    for (final stone in await StoneRepository().getAllStones()) {
      expect(trends[stone.id]!.shared, isNotEmpty, reason: stone.id);
    }
    final model = HomeModel();
    await model.load();
    expect(model.trends, hasLength(HomeModel.shownTrends));
    final people = model.trends.map((trend) => trend.trend.people).toList();
    expect(people, [...people]..sort((a, b) => b.compareTo(a)));
  });
}
