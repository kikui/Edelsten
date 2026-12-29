import 'package:edelsten/core/models/quote.dart';
import 'package:edelsten/core/repositories/quote_repository.dart';
import 'package:edelsten/core/stone_ranking.dart';
import 'package:edelsten/core/viewmodels/community_model.dart';
import 'package:edelsten/locator.dart';

/// L'accueil : les pierres dont le ressenti est le plus partagé, et la phrase
/// du jour.
class HomeModel extends CommunityModel {
  static const int shownTrends = 5;

  final QuoteRepository _quoteRepo = locator<QuoteRepository>();

  /// Null tant qu'elle n'est pas lue, ou si elle est illisible : l'accueil
  /// s'en passe.
  Quote? quote;

  List<StoneTrend> get trends => rankStones(
    stones,
    trendsByStone,
    (trends) => trends.shared.firstOrNull,
  ).take(shownTrends).toList();

  @override
  Future<void> load() => Future.wait([super.load(), loadQuote()]);

  @override
  Future<void> refresh() => Future.wait([super.refresh(), loadQuote()]);

  /// À part des tendances : l'une peut manquer sans l'autre. À relire quand
  /// l'appli revient au premier plan, le jour ayant pu changer.
  Future<void> loadQuote() async {
    try {
      quote = await _quoteRepo.getToday();
      notifyListeners();
    } catch (_) {}
  }
}
