import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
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

  /// Vrai s'il y en a peut-être de plus anciennes, à lire par [loadOlder].
  bool more = false;
  bool loadingOlder = false;
  bool olderFailed = false;

  /// Vrai si les dernières demandées ont toutes déjà mon avis, ou n'existent
  /// pas : l'écran doit le dire, sinon l'appui semblerait sans effet.
  bool nothingOlder = false;

  Future<void> load() async {
    // Il finira par montrer tout ce qui est lu.
    if (loadingOlder) return;
    try {
      final (:stones, :pending) = await _read();
      _stones = stones;
      corrections = _known(pending.corrections);
      more = pending.more;
      failed = false;
      olderFailed = false;
      nothingOlder = false;
    } catch (_) {
      // Au retour d'un autre écran, ce qui est déjà affiché reste.
      failed = corrections.isEmpty && !more;
    }
    notifyListeners();
  }

  /// Ajoute les suivantes sous celles de l'écran, qui restent en place, même
  /// celles que je viens d'approuver.
  Future<void> loadOlder() async {
    if (loadingOlder) return;
    loadingOlder = true;
    olderFailed = false;
    nothingOlder = false;
    notifyListeners();
    try {
      final (:stones, :pending) = await _read(older: true);
      _stones = stones;
      final added = [
        for (final correction in _known(pending.corrections))
          if (!has(correction)) correction,
      ];
      corrections = [...corrections, ...added];
      more = pending.more;
      nothingOlder = added.isEmpty;
    } catch (_) {
      olderFailed = true;
    }
    loadingOlder = false;
    notifyListeners();
  }

  Future<({Map<String, Stone> stones, PendingList pending})> _read({
    bool older = false,
  }) async => (
    stones: {
      for (final stone in await _stoneRepo.getAllStones()) stone.id: stone,
    },
    pending: await correctionRepo.getPending(older: older),
  );

  /// Une version plus récente de l'appli peut connaître d'autres pierres ;
  /// celle-ci a pu reprendre la correction depuis.
  List<Correction> _known(List<Correction> pending) => [
    for (final correction in pending)
      if (_stones[correction.stoneId] case final stone?
          when !correction.isShipped(stone))
        correction,
  ];
}
