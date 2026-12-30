import 'package:edelsten/core/models/chakra.dart';
import 'package:edelsten/core/models/feeling_word.dart';
import 'package:edelsten/core/stone_ranking.dart';
import 'package:edelsten/core/viewmodels/community_model.dart';

/// Chercher une pierre par ce qu'on veut ressentir : un mot ou un chakra, un
/// seul à la fois, car les tendances comptent les personnes nom par nom.
class FeelingSearchModel extends CommunityModel {
  FeelingWord? word;

  /// Jamais en même temps que [word].
  Chakra? chakra;

  /// Les pierres où quelqu'un a choisi [word], même une seule personne.
  List<StoneTrend> get results {
    final word = this.word;
    return word == null
        ? const []
        : rankStones(stones, trendsByStone, (trends) => trends.of(word));
  }

  /// Les pierres pour lesquelles quelqu'un a cité [chakra], même une seule
  /// personne.
  List<StoneChakra> get chakraResults {
    final chakra = this.chakra;
    return chakra == null
        ? const []
        : rankStonesByChakra(stones, trendsByStone, chakra);
  }

  /// Choisit [value] ; le choisir de nouveau l'enlève.
  void toggle(FeelingWord value) {
    word = word == value ? null : value;
    chakra = null;
    notifyListeners();
  }

  /// De même pour un chakra.
  void toggleChakra(Chakra value) {
    chakra = chakra == value ? null : value;
    word = null;
    notifyListeners();
  }
}
