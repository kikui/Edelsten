import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';

/// Un écran qui montre les pierres par ce que la communauté y ressent.
abstract class CommunityModel extends BaseModel {
  final FeelingRepository _feelingRepo = locator<FeelingRepository>();
  final StoneRepository _stoneRepo = locator<StoneRepository>();

  List<Stone> stones = const [];
  Map<String, StoneTrends> trendsByStone = const {};
  bool failed = false;

  bool get isSample => _feelingRepo.isSample;

  Future<void> load() async {
    failed = false;
    setState(ViewState.busy);
    try {
      await _read();
    } catch (_) {
      failed = true;
    }
    setState(ViewState.idle);
  }

  /// Au retour d'un autre écran, où j'ai pu écrire ou voter. En cas d'échec,
  /// ce qui est déjà affiché reste.
  Future<void> refresh() async {
    try {
      await _read();
      failed = false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _read() async {
    // Demandées tout de suite, sans attendre les pierres. Leur échec se voit
    // plus bas, sauf si les pierres échouent d'abord.
    final trends = _feelingRepo.getTrends()..ignore();
    // Livrées avec l'appli : lues même si la communauté est injoignable.
    stones = await _stoneRepo.getAllStones();
    trendsByStone = await trends;
  }
}
