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

  /// Les autres pierres du catalogue livré, lu avec celle-ci.
  List<Stone> others = const [];

  bool get isFavory => _favorites.contains(stone?.id ?? '');

  Future<void> getStone(String stoneId) async {
    setState(ViewState.busy);
    try {
      await _favorites.load();
      stone = await _stoneRepo.getOneStone(stoneId);
      others = [
        for (final other in await _stoneRepo.getAllStones())
          if (other.id != stoneId) other,
      ];
    } catch (_) {
      stone = null;
    }
    setState(ViewState.idle);
  }

  Future<void> toggleFavory() async {
    final stoneId = stone?.id;
    if (stoneId == null) return;
    final saved = _favorites.toggle(stoneId);
    notifyListeners();
    await saved;
    notifyListeners();
  }
}
