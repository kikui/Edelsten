import 'package:edelsten/core/models/feeling_word.dart';
import 'package:edelsten/core/stone_ranking.dart';
import 'package:edelsten/core/viewmodels/community_model.dart';

/// Chercher une pierre par ce qu'on veut ressentir : un mot à la fois, car les
/// tendances comptent les personnes mot par mot.
class FeelingSearchModel extends CommunityModel {
  FeelingWord? word;

  /// Les pierres où quelqu'un a choisi [word], même une seule personne.
  List<StoneTrend> get results {
    final word = this.word;
    return word == null
        ? const []
        : rankStones(stones, trendsByStone, (trends) => trends.of(word));
  }

  /// Choisit [value] ; le choisir de nouveau l'enlève.
  void toggle(FeelingWord value) {
    word = word == value ? null : value;
    notifyListeners();
  }
}
