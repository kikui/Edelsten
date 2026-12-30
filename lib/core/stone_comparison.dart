import 'package:edelsten/core/models/stone.dart';

/// Ce que [first] et [second] ont en commun, dans l'ordre de [first].
List<T> inCommon<T>(Iterable<T> first, Iterable<T> second) {
  final others = second.toSet();
  return [
    for (final item in first.toSet())
      if (others.contains(item)) item,
  ];
}

/// La plus dure des deux, ou null si leurs duretés se touchent ou si l'une est
/// inconnue : « 7 » et « 6,5 à 7 » ne se départagent pas.
Stone? harderOf(Stone first, Stone second) {
  final a = first.hardnessRange;
  final b = second.hardnessRange;
  if (a == null || b == null) return null;
  if (a.min > b.max) return first;
  return b.min > a.max ? second : null;
}
