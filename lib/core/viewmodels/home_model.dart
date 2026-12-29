import 'package:edelsten/core/stone_ranking.dart';
import 'package:edelsten/core/viewmodels/community_model.dart';

/// L'accueil : les pierres dont le ressenti est le plus partagé.
class HomeModel extends CommunityModel {
  static const int shownTrends = 5;

  List<StoneTrend> get trends => rankStones(
    stones,
    trendsByStone,
    (trends) => trends.shared.firstOrNull,
  ).take(shownTrends).toList();
}
