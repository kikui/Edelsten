import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';

/// Une pierre et le mot sur lequel le plus de personnes s'y retrouvent.
typedef HomeTrend = ({Stone stone, WordTrend top, int people});

/// L'accueil : les pierres dont le ressenti est le plus partagé.
class HomeModel extends BaseModel {
  static const int shownTrends = 5;

  final FeelingRepository _feelingRepo = locator<FeelingRepository>();
  final StoneRepository _stoneRepo = locator<StoneRepository>();

  List<HomeTrend> trends = const [];
  bool failed = false;

  bool get isSample => _feelingRepo.isSample;

  Future<void> load() async {
    failed = false;
    setState(ViewState.busy);
    try {
      trends = await _read();
    } catch (_) {
      failed = true;
    }
    setState(ViewState.idle);
  }

  /// Au retour d'un autre écran, où j'ai pu écrire ou voter. En cas d'échec,
  /// les tendances déjà affichées restent.
  Future<void> refresh() async {
    try {
      trends = await _read();
      failed = false;
      notifyListeners();
    } catch (_) {}
  }

  Future<List<HomeTrend>> _read() async {
    final byStone = await _feelingRepo.getTrends();
    final found = <HomeTrend>[];
    for (final stone in await _stoneRepo.getAllStones()) {
      final trends = byStone[stone.id];
      final top = trends?.shared.firstOrNull;
      if (trends == null || top == null) continue;
      found.add((stone: stone, top: top, people: trends.people));
    }
    found.sort((a, b) {
      final byPeople = b.top.people.compareTo(a.top.people);
      if (byPeople != 0) return byPeople;
      // À égalité, là où l'accord est le plus net.
      final byShare = a.people.compareTo(b.people);
      return byShare != 0 ? byShare : a.stone.id.compareTo(b.stone.id);
    });
    return found.take(shownTrends).toList();
  }
}
