import 'dart:async';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/stone_order.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

/// Des ressentis dont la lecture attend qu'on la laisse finir.
class _SlowFeelings extends FlakyFeelings {
  _SlowFeelings(super.real);

  final gate = Completer<void>();

  @override
  Future<Map<String, StoneTrends>> getTrends() async {
    await gate.future;
    return super.getTrends();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => locator.reset());

  FlakyFeelings useCommunity({bool slow = false}) {
    useMemoryStore(favorites: ['quartz', 'ruby']);
    final real = SampleFeelingRepository(bundle: FakeBundle(sampleFeelings));
    final feelings = slow ? _SlowFeelings(real) : FlakyFeelings(real);
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
    );
    return feelings;
  }

  List<String> shown(StoneListModel model) => [
    for (final stone in model.visibleStones) stone.id,
  ];

  test('la dureté : le milieu de l’intervalle, inconnue en dernier', () {
    Stone stone(String id, String hardness) =>
        Stone(id: id, title: id, hardness: hardness);
    final stones = [
      stone('a', ''),
      stone('b', '5 à 7,5'),
      stone('c', '7'),
      stone('d', '6,5 à 7,5'),
      stone('e', '10'),
    ];
    final sorted = sortStones(stones, StoneOrder.hardness, const {});
    // À égalité, l'ordre d'arrivée.
    expect([for (final stone in sorted) stone.id], ['e', 'c', 'd', 'b', 'a']);
    expect(sortStones(stones, StoneOrder.name, const {}), stones);
  });

  test('par ressentis : une seule lecture, et le nom départage', () async {
    final feelings = useCommunity();
    final model = StonesModel();
    await model.loadStones();
    await model.sortBy(StoneOrder.hardness);
    expect(shown(model), ['ruby', 'emerald', 'amethyst', 'quartz', 'obsidian']);
    expect(model.rankLabel(model.visibleStones[1]), 'Dureté 7,5 à 8');
    expect(feelings.trendReads, 0);

    expect(await model.sortBy(StoneOrder.people), isTrue);
    expect(shown(model), ['ruby', 'amethyst', 'emerald', 'obsidian', 'quartz']);
    expect(model.rankLabel(model.visibleStones[0]), '10 personnes');
    expect(model.rankLabel(model.visibleStones[1]), 'Aucun ressenti');
    await model.sortBy(StoneOrder.name);
    expect(model.rankLabel(model.visibleStones[0]), isNull);
    await model.sortBy(StoneOrder.people);
    model.refresh();
    expect(feelings.trendReads, 1);

    // Avec la recherche et les filtres.
    model.toggleFilter(model.filters.families, 'Silicates');
    await model.sortBy(StoneOrder.hardness);
    expect(shown(model), ['emerald', 'amethyst', 'quartz']);
  });

  test('au retour d’une fiche où j’ai écrit, le nombre suit', () async {
    final feelings = useCommunity();
    final model = FavoritesModel();
    await model.loadStones();
    await model.sortBy(StoneOrder.people);
    expect(shown(model), ['ruby', 'quartz']);
    final fiche = FeelingsModel();
    await fiche.load('quartz');
    await fiche.publish(author: 'Moi', words: {FeelingWord.calme}, text: '');
    final reads = feelings.trendReads;
    model.refresh();
    expect(model.rankLabel(model.visibleStones.last), '1 personne');
    expect(feelings.trendReads, reads);
  });

  test(
    'ressentis illisibles : l’ordre d’avant reste, puis on réessaie',
    () async {
      final feelings = useCommunity()..working = false;
      final model = StonesModel();
      await model.loadStones();
      await model.sortBy(StoneOrder.hardness);
      expect(await model.sortBy(StoneOrder.people), isFalse);
      expect(model.order, StoneOrder.hardness);
      expect(model.pendingOrder, isNull);
      feelings.working = true;
      expect(await model.sortBy(StoneOrder.people), isTrue);
      expect(model.order, StoneOrder.people);
    },
  );

  test('un autre choix avant la réponse l’emporte, sans relire', () async {
    final feelings = useCommunity(slow: true) as _SlowFeelings;
    final model = StonesModel();
    await model.loadStones();
    final first = model.sortBy(StoneOrder.people);
    expect(model.pendingOrder, StoneOrder.people);
    expect(model.order, StoneOrder.name);
    await model.sortBy(StoneOrder.hardness);
    final again = model.sortBy(StoneOrder.people);
    await model.sortBy(StoneOrder.hardness);
    feelings.gate.complete();
    expect(await first, isTrue);
    expect(await again, isTrue);
    expect(model.order, StoneOrder.hardness);
    expect(feelings.trendReads, 1);
  });

  test('écran fermé avant l’échec : rien à dire', () async {
    final feelings = useCommunity(slow: true) as _SlowFeelings;
    feelings.working = false;
    final model = StonesModel();
    await model.loadStones();
    final sorting = model.sortBy(StoneOrder.people);
    model.dispose();
    feelings.gate.complete();
    expect(await sorting, isTrue);
  });
}
