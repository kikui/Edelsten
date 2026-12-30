import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/recurring_trends.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/locator.dart';

class FavoritesModel extends StoneListModel {
  final StoneRepository _stoneRepo = locator<StoneRepository>();

  /// Un favori dont la pierre a quitté le catalogue est ignoré.
  @override
  Future<List<Stone>> fetchStones() async {
    if (!favorites.loaded) throw StateError('favoris illisibles');
    final stones = await _stoneRepo.getAllStones();
    return stones.where((stone) => favorites.contains(stone.id)).toList();
  }

  @override
  Future<void> loadStones() async {
    await super.loadStones();
    await loadRecurring();
  }

  /// Vrai si les ressentis, demandés pour le résumé, sont illisibles.
  bool recurringFailed = false;

  /// Les favoris de l'écran, moins ceux que je viens d'en retirer.
  Iterable<String> get _favoriteIds => [
    for (final stone in stones)
      if (favorites.contains(stone.id)) stone.id,
  ];

  int get favoriteCount => _favoriteIds.length;

  /// Il faut deux favoris pour que quelque chose puisse revenir.
  bool get canRecur => favoriteCount >= RecurringTrends.minStones;

  /// Ce qui revient parmi mes favoris ; null tant que les tendances ne sont pas
  /// lues. Les recherches et les filtres n'y changent rien.
  RecurringTrends? get recurring {
    final trends = this.trends;
    return trends == null ? null : RecurringTrends.of(_favoriteIds, trends);
  }

  /// Une lecture en ligne au plus, partagée avec le tri par ressentis. Avec
  /// moins de deux favoris, rien n'est lu.
  Future<void> loadRecurring() async {
    if (!canRecur) return;
    recurringFailed = false;
    notifyListeners();
    try {
      await readTrends();
    } catch (_) {
      recurringFailed = true;
    }
    notifyListeners();
  }
}
