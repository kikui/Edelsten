import 'package:edelsten/core/models/quote.dart';
import 'package:edelsten/core/new_stones.dart';
import 'package:edelsten/core/repositories/quote_repository.dart';
import 'package:edelsten/core/repositories/request_repository.dart';
import 'package:edelsten/core/stone_ranking.dart';
import 'package:edelsten/core/viewmodels/community_model.dart';
import 'package:edelsten/locator.dart';

/// L'accueil : les pierres dont le ressenti est le plus partagé, celles entrées
/// récemment au catalogue, et la phrase du jour.
class HomeModel extends CommunityModel {
  static const int shownTrends = 5;

  final QuoteRepository _quoteRepo = locator<QuoteRepository>();
  final RequestRepository _requestRepo = locator<RequestRepository>();

  Set<String> _asked = const {};

  /// Null tant qu'elle n'est pas lue, ou si elle est illisible : l'accueil
  /// s'en passe.
  Quote? quote;

  List<StoneTrend> get trends => rankStones(
    stones,
    trendsByStone,
    (trends) => trends.shared.firstOrNull,
  ).take(shownTrends).toList();

  /// Sans aucune lecture en ligne : le catalogue est livré avec l'appli, et mes
  /// demandes sont retenues sur l'appareil.
  List<NewStone> get recent =>
      newStones(stones, today: DateTime.now(), asked: _asked);

  @override
  Future<void> load() => Future.wait([super.load(), loadQuote(), _loadAsked()]);

  @override
  Future<void> refresh() =>
      Future.wait([super.refresh(), loadQuote(), _loadAsked()]);

  /// Illisibles, les nouvelles pierres s'affichent sans dire lesquelles
  /// j'attendais.
  Future<void> _loadAsked() async {
    try {
      _asked = await _requestRepo.getAsked();
      notifyListeners();
    } catch (_) {}
  }

  /// À part des tendances : l'une peut manquer sans l'autre. À relire quand
  /// l'appli revient au premier plan, le jour ayant pu changer.
  Future<void> loadQuote() async {
    try {
      quote = await _quoteRepo.getToday();
      notifyListeners();
    } catch (_) {}
  }
}
