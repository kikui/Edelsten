import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/models/stone_trends.dart';

/// L'ordre d'une liste de pierres.
enum StoneOrder {
  name('Par nom'),
  hardness('Les plus dures'),
  people('Les plus ressenties');

  const StoneOrder(this.label);

  final String label;
}

/// Combien de personnes ont dit leur ressenti sur [stone].
int peopleOf(Stone stone, Map<String, StoneTrends> trends) =>
    trends[stone.id]?.people ?? 0;

/// [stones] dans l'[order] voulu. Elles arrivent par nom, l'ordre du catalogue
/// (ou de la recherche), qui départage aussi les égalités.
List<Stone> sortStones(
  List<Stone> stones,
  StoneOrder order,
  Map<String, StoneTrends> trends,
) {
  final num Function(Stone) rank;
  switch (order) {
    case StoneOrder.name:
      return stones;
    case StoneOrder.hardness:
      rank = _hardness;
    case StoneOrder.people:
      rank = (stone) => peopleOf(stone, trends);
  }
  final ranked = [
    for (final (index, stone) in stones.indexed)
      (index: index, stone: stone, rank: rank(stone)),
  ];
  ranked.sort((a, b) {
    final byRank = b.rank.compareTo(a.rank);
    return byRank != 0 ? byRank : a.index.compareTo(b.index);
  });
  return [for (final item in ranked) item.stone];
}

/// Le milieu de l'intervalle : « 5 à 7,5 » passe après « 7 ». Inconnue : en
/// dernier.
double _hardness(Stone stone) {
  final range = stone.hardnessRange;
  return range == null ? -1 : (range.min + range.max) / 2;
}
