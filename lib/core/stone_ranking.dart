import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/name_search.dart';

/// Une pierre, un mot, et combien de personnes s'y retrouvent sur [people] qui
/// ont donné leur avis.
typedef StoneTrend = ({Stone stone, WordTrend trend, int people});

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
    return byShare != 0
        ? byShare
        : searchKey(a.stone.title).compareTo(searchKey(b.stone.title));
  });
}
