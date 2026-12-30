import 'dart:math';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/name_search.dart';

/// Une pierre au ressenti proche d'une autre, et les mots qu'elles partagent,
/// le plus marquant d'abord.
typedef CloseStone = ({Stone stone, List<FeelingWord> words});

/// En dessous de cette part de ressenti en commun, deux pierres ne sont pas
/// proches : mieux vaut n'en montrer aucune.
const double minCloseness = 1 / 3;

/// Les pierres au ressenti le plus proche de [stoneId], au plus [limit]. On
/// compare des parts (« 6 personnes sur 10 : calme »), pas des nombres : une
/// pierre peu commentée peut être proche d'une autre qui l'est beaucoup. Un mot
/// choisi par une seule personne ne compte pas, comme dans les tendances.
List<CloseStone> closeStones(
  String stoneId,
  Iterable<Stone> stones,
  Map<String, StoneTrends> byStone, {
  int limit = 3,
}) {
  final reference = _shares(byStone[stoneId]);
  if (reference.isEmpty) return const [];
  final found = <({CloseStone close, double closeness})>[];
  for (final stone in stones) {
    if (stone.id == stoneId) continue;
    final shares = _shares(byStone[stone.id]);
    final common = {
      for (final word in reference.keys)
        if (shares.containsKey(word))
          word: min(reference[word]!, shares[word]!),
    };
    final closeness = _sum(common) / _sum(_largest(reference, shares));
    if (closeness < minCloseness) continue;
    final words = common.keys.toList()
      ..sort((a, b) {
        final byShare = common[b]!.compareTo(common[a]!);
        return byShare != 0 ? byShare : a.index.compareTo(b.index);
      });
    found.add((close: (stone: stone, words: words), closeness: closeness));
  }
  found.sort((a, b) {
    final byCloseness = b.closeness.compareTo(a.closeness);
    return byCloseness != 0
        ? byCloseness
        : searchKey(a.close.stone.title)
              .compareTo(searchKey(b.close.stone.title));
  });
  return [for (final stone in found.take(limit)) stone.close];
}

/// La part des personnes qui se retrouvent dans chaque mot partagé.
Map<FeelingWord, double> _shares(StoneTrends? trends) => {
  if (trends != null)
    for (final trend in trends.shared) trend.word: trend.people / trends.people,
};

Map<FeelingWord, double> _largest(
  Map<FeelingWord, double> a,
  Map<FeelingWord, double> b,
) => {
  for (final word in {...a.keys, ...b.keys})
    word: max(a[word] ?? 0, b[word] ?? 0),
};

double _sum(Map<FeelingWord, double> shares) =>
    shares.values.fold(0, (sum, share) => sum + share);
