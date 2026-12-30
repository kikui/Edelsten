import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/models/stone_request.dart';

/// Une pierre entrée récemment, et si je l'avais demandée.
typedef NewStone = ({Stone stone, bool asked});

/// Au-delà, une pierre n'est plus une nouveauté.
const int newStoneDays = 60;

/// Les pierres entrées depuis moins de [newStoneDays] jours : celles que j'avais
/// demandées ([asked], identifiants de demandes) d'abord, toutes, puis les plus
/// récentes, [shown] en tout si les miennes n'en prennent pas plus.
///
/// Celles du premier jour, le catalogue de départ, ne sont jamais des
/// nouveautés : sinon tout le serait. Entrées le même jour, elles passent chacune
/// leur tour, un jour après l'autre : par ordre alphabétique, on ne verrait
/// jamais que les premières.
List<NewStone> newStones(
  List<Stone> stones, {
  required DateTime today,
  Set<String> asked = const {},
  int shown = 6,
}) {
  // En UTC, où chaque jour dure 24 h, même au changement d'heure.
  final day = DateTime.utc(today.year, today.month, today.day);
  final byDate = <DateTime, List<Stone>>{};
  for (final stone in stones) {
    if (stone.added case final added?) (byDate[added] ??= []).add(stone);
  }
  final dates = byDate.keys.toList()..sort((a, b) => b.compareTo(a));
  if (dates.isEmpty) return const [];
  dates.removeLast();

  final mine = <NewStone>[];
  final others = <NewStone>[];
  for (final date in dates) {
    if (day.difference(date).inDays >= newStoneDays) continue;
    final batch = byDate[date]!;
    final first = day.difference(DateTime.utc(2026)).inDays * shown;
    for (var i = 0; i < batch.length; i++) {
      final stone = batch[(first + i) % batch.length];
      final wanted = asked.contains(StoneRequest.idOf(stone.title));
      (wanted ? mine : others).add((stone: stone, asked: wanted));
    }
  }
  return [
    ...mine,
    ...others.take(mine.length < shown ? shown - mine.length : 0),
  ];
}
