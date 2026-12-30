import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/name_search.dart';

/// Une pierre, un mot, et combien de personnes s'y retrouvent sur [people] qui
/// ont donné leur avis.
typedef StoneTrend = ({Stone stone, WordTrend trend, int people});

/// Une pierre, un chakra, et combien de personnes l'ont cité pour elle. Sans
/// total : les autres n'ont pas dit non, c'est facultatif.
typedef StoneChakra = ({Stone stone, ChakraTrend trend});

/// Les pierres pour lesquelles [pick] retient un mot : le plus de personnes
/// d'abord, puis l'accord le plus net, puis le nom.
List<StoneTrend> rankStones(
  Iterable<Stone> stones,
  Map<String, StoneTrends> byStone,
  WordTrend? Function(StoneTrends trends) pick,
) {
  final found = <StoneTrend>[];
  for (final stone in stones) {
    final trends = byStone[stone.id];
    if (trends == null) continue;
    final trend = pick(trends);
    if (trend == null) continue;
    found.add((stone: stone, trend: trend, people: trends.people));
  }
  return found..sort((a, b) {
    final byPeople = b.trend.people.compareTo(a.trend.people);
    if (byPeople != 0) return byPeople;
    // À égalité, moins d'avis en tout veut dire une plus grande part.
    final byShare = a.people.compareTo(b.people);
    return byShare != 0 ? byShare : _byTitle(a.stone, b.stone);
  });
}

/// Les pierres pour lesquelles quelqu'un a cité [chakra] : le plus de personnes
/// d'abord, puis le nom.
List<StoneChakra> rankStonesByChakra(
  Iterable<Stone> stones,
  Map<String, StoneTrends> byStone,
  Chakra chakra,
) =>
    [
      for (final stone in stones)
        if (byStone[stone.id]?.ofChakra(chakra) case final trend?)
          (stone: stone, trend: trend),
    ]..sort((a, b) {
      final byPeople = b.trend.people.compareTo(a.trend.people);
      return byPeople != 0 ? byPeople : _byTitle(a.stone, b.stone);
    });

int _byTitle(Stone a, Stone b) =>
    searchKey(a.title).compareTo(searchKey(b.title));
