import 'package:edelsten/core/models/stone.dart';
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
}
