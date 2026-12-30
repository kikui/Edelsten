import 'package:edelsten/core/models/chakra.dart';
import 'package:edelsten/core/models/feeling_word.dart';
import 'package:edelsten/core/models/stone_trends.dart';

/// Un mot ou un chakra, et sur combien de pierres il fait partie des tendances.
typedef Recurring<T> = ({T name, int stones});

/// Ce qui revient d'une pierre à l'autre parmi celles de [stoneIds].
///
/// D'une pierre ne comptent que ses tendances, celles que sa fiche montre :
/// avec une grande communauté, presque tous les mots finissent sinon par être
/// choisis pour toutes.
class RecurringTrends {
  factory RecurringTrends.of(
    Iterable<String> stoneIds,
    Map<String, StoneTrends> trends,
  ) {
    final found = [for (final id in stoneIds) ?trends[id]];
    return RecurringTrends._(
      _rank([
        for (final stone in found)
          for (final trend in stone.shared.take(StoneTrends.shown))
            (trend.word, trend.people),
      ]),
      _rank([
        for (final stone in found)
          for (final trend in stone.sharedChakras.take(StoneTrends.shown))
            (trend.chakra, trend.people),
      ]),
    );
  }

  RecurringTrends._(this.words, this.chakras);

  /// En dessous, rien ne revient.
  static const int minStones = 2;

  static const int shown = 3;

  /// Sur le plus de pierres d'abord, puis choisi par le plus de personnes, puis
  /// dans l'ordre de la liste.
  static List<Recurring<T>> _rank<T extends Enum>(List<(T, int)> found) {
    final stones = <T, int>{};
    final people = <T, int>{};
    for (final (name, count) in found) {
      stones[name] = (stones[name] ?? 0) + 1;
      people[name] = (people[name] ?? 0) + count;
    }
    final names =
        stones.keys.where((name) => stones[name]! >= minStones).toList()
          ..sort((a, b) {
            final byStones = stones[b]!.compareTo(stones[a]!);
            if (byStones != 0) return byStones;
            final byPeople = people[b]!.compareTo(people[a]!);
            return byPeople != 0 ? byPeople : a.index.compareTo(b.index);
          });
    return [
      for (final name in names.take(shown)) (name: name, stones: stones[name]!),
    ];
  }

  /// [shown] au plus, chacun sur [minStones] pierres au moins.
  final List<Recurring<FeelingWord>> words;
  final List<Recurring<Chakra>> chakras;

  bool get isEmpty => words.isEmpty && chakras.isEmpty;
}
