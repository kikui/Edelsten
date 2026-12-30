import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/viewmodels/feeling_list_model.dart';
import 'package:edelsten/locator.dart';

/// Sur l'accueil : les derniers ressentis écrits, toutes pierres confondues, les
/// plus récents d'abord.
class LatestFeelingsModel extends FeelingListModel {
  final StoneRepository _stoneRepo = locator<StoneRepository>();

  Map<String, Stone> _stones = const {};
  bool failed = false;

  /// Faux jusqu'à la première réponse, bonne ou mauvaise.
  bool loaded = false;

  /// La pierre d'un de ces [feelings].
  Stone stoneOf(Feeling feeling) => _stones[feeling.stoneId]!;

  Future<void> load() async {
    try {
      final stones = {
        for (final stone in await _stoneRepo.getAllStones()) stone.id: stone,
      };
      final latest = await feelingRepo.getLatest();
      _stones = stones;
      feelings = [
        for (final feeling in latest)
          // Une version plus récente de l'appli peut connaître d'autres pierres.
          if (stones.containsKey(feeling.stoneId)) feeling,
      ];
      failed = false;
    } catch (_) {
      // Au retour d'un autre écran, ce qui est déjà affiché reste.
      failed = feelings.isEmpty;
    }
    loaded = true;
    notifyListeners();
  }
}
