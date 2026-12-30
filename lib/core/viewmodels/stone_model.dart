import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/services/favorites_service.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';

class StoneModel extends BaseModel {
  final StoneRepository _stoneRepo = locator<StoneRepository>();
  final FavoritesService _favorites = locator<FavoritesService>();

  /// Null pendant le chargement, ou si la pierre est introuvable.
  Stone? stone;

  bool get isFavory => _favorites.contains(stone?.id ?? '');

  Future<void> getStone(String stoneId) async {
    setState(ViewState.busy);
    try {
      await _favorites.load();
      stone = await _stoneRepo.getOneStone(stoneId);
    } catch (_) {
      stone = null;
    }
    setState(ViewState.idle);
  }

  /// Les pierres à comparer à celle-ci : le catalogue livré, déjà en mémoire,
  /// sans elle.
  Future<List<Stone>> getOtherStones() async => [
    for (final other in await _stoneRepo.getAllStones())
      if (other.id != stone?.id) other,
  ];

  Future<void> toggleFavory() async {
    final stoneId = stone?.id;
    if (stoneId == null) return;
    final saved = _favorites.toggle(stoneId);
    notifyListeners();
    await saved;
    notifyListeners();
  }
}
