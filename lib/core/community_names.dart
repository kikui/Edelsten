import 'package:edelsten/core/models/correction.dart';
import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/models/stone_field.dart';
import 'package:edelsten/core/name_search.dart';

/// Parmi [proposals], les autres noms à montrer et à chercher : assez approuvés,
/// et qui ne sont le nom d'aucune pierre de [catalog], le catalogue entier (les
/// règles Firestore ne le connaissent pas). Chacun une fois par pierre, les plus
/// approuvés d'abord.
List<Correction> usableNames(
  Iterable<Stone> catalog,
  Iterable<Correction> proposals,
) {
  final names = [
    for (final correction in proposals)
      if (correction.field == StoneField.otherNames && correction.adopted)
        correction,
  ];
  if (names.isEmpty) return const [];
  names.sort((a, b) {
    final byApprovals = b.approvals.compareTo(a.approvals);
    return byApprovals != 0 ? byApprovals : b.date.compareTo(a.date);
  });
  final taken = {
    for (final stone in catalog)
      for (final name in [stone.title, ...stone.otherNames]) searchKey(name),
  };
  final seen = <(String, String)>{};
  return [
    for (final name in names)
      if (searchKey(name.value) case final key
          when !taken.contains(key) && seen.add((name.stoneId, key)))
        name,
  ];
}

/// [stones], chacune avec les noms que [names], donnés par [usableNames], lui
/// ajoutent, à la place de ceux qu'elle avait. Une pierre sans changement reste
/// le même objet.
List<Stone> addNames(List<Stone> stones, List<Correction> names) {
  final byStone = <String, List<String>>{};
  for (final name in names) {
    (byStone[name.stoneId] ??= []).add(name.value);
  }
  if (byStone.isEmpty && stones.every((s) => s.communityNames.isEmpty)) {
    return stones;
  }
  return [
    for (final stone in stones)
      byStone[stone.id] == null && stone.communityNames.isEmpty
          ? stone
          : stone.withCommunityNames(byStone[stone.id] ?? const []),
  ];
}
