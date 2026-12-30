import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/viewmodels/correction_list_model.dart';
import 'package:edelsten/locator.dart';

/// Sur l'accueil : les corrections et les photos des autres qui attendent mon
/// approbation, toutes pierres confondues, les plus récentes d'abord.
class PendingModel extends CorrectionListModel {
  final StoneRepository _stoneRepo = locator<StoneRepository>();

  Map<String, Stone> _stones = const {};
  bool failed = false;

  /// La pierre d'une de ces [corrections].
  Stone stoneOf(Correction correction) => _stones[correction.stoneId]!;

  Future<void> load() async {
    try {
      final stones = {
        for (final stone in await _stoneRepo.getAllStones()) stone.id: stone,
      };
      final pending = await correctionRepo.getPending();
      _stones = stones;
      corrections = [
        for (final correction in pending)
          // Une version plus récente de l'appli peut connaître d'autres
          // pierres ; celle-ci a pu reprendre la correction depuis.
          if (stones[correction.stoneId] case final stone?
              when !correction.isShipped(stone))
            correction,
      ];
      failed = false;
    } catch (_) {
      // Au retour d'un autre écran, ce qui est déjà affiché reste.
      failed = corrections.isEmpty;
    }
    notifyListeners();
  }
}
