import 'package:edelsten/core/helper/favory_helper.dart';
import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';

class StoneModel extends BaseModel {
  final StoneRepository _stoneRepo = locator<StoneRepository>();
  final FavoryHelper _favoryHelper = FavoryHelper();

  /// Null pendant le chargement, ou si la pierre est introuvable.
  Stone? stone;

  bool get isFavory => _favoryHelper.isFavory(stone?.id ?? '');

  Future<void> getStone(String stoneId) async {
    setState(ViewState.busy);
    try {
      stone = await _stoneRepo.getOneStone(stoneId);
    } catch (_) {
      stone = null;
    }
    setState(ViewState.idle);
  }

  Future<void> toggleFavory() async {
    final stoneId = stone?.id;
    if (stoneId == null) return;
    final saved = _favoryHelper.toggleFavory(stoneId);
    notifyListeners();
    await saved;
    notifyListeners();
  }
}
