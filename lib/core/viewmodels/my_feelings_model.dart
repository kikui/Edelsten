import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/repositories/request_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/core/viewmodels/requests_model.dart';
import 'package:edelsten/locator.dart';

/// Une pierre, mes ressentis et mes votes, mes corrections et mes approbations.
typedef MyStone = ({
  Stone stone,
  List<Feeling> feelings,
  List<Correction> corrections,
});

/// Un ressenti et une correction peuvent avoir le même identifiant.
typedef _Key = (Type, String);

/// Ce qui ordonne une liste.
typedef _Rank = ({bool mine, bool gone, DateTime date});

/// Tout ce que j'ai écrit, voté, corrigé et approuvé, pierre par pierre, puis les
/// pierres absentes que je demande. Les actions rendent faux en cas d'échec ; l'écran garde alors ce qui n'a pas été effacé.
class MyFeelingsModel extends BaseModel {
  final FeelingRepository _feelingRepo = locator<FeelingRepository>();
  final CorrectionRepository _correctionRepo = locator<CorrectionRepository>();
  final RequestRepository _requestRepo = locator<RequestRepository>();
  final StoneRepository _stoneRepo = locator<StoneRepository>();

  /// Dans l'ordre du catalogue ; sur chacune, dans les deux listes, ce que j'ai
  /// écrit d'abord, puis du plus récent au plus ancien, ce qui ne se montre plus
  /// à la fin.
  List<MyStone> stones = const [];

  /// Les plus soutenues d'abord.
  List<StoneRequest> requests = const [];
  Map<String, Stone> _catalog = const {};
  bool failed = false;

  /// Vrai pendant [removeAll].
  bool clearing = false;

  final Set<_Key> _removing = {};

  /// Change à chaque effacement : une lecture commencée avant est périmée.
  int _removals = 0;

  bool get isSample => _feelingRepo.isSample;

  Iterable<Feeling> get _feelings => stones.expand((stone) => stone.feelings);
  Iterable<Correction> get _corrections =>
      stones.expand((stone) => stone.corrections);
  int get written => _feelings.where((feeling) => feeling.mine).length;
  int get voted => _feelings.where((feeling) => !feeling.mine).length;
  int get proposed =>
      _corrections.where((correction) => correction.mine).length;
  int get approved =>
      _corrections.where((correction) => !correction.mine).length;
  int get total => _feelings.length + _corrections.length + requests.length;

  /// La pierre demandée, si elle est entrée au catalogue depuis.
  Stone? stoneOf(StoneRequest request) => _catalog[request.id];

  static _Key _feelingKey(Feeling feeling) => (Feeling, feeling.id);
  static _Key _correctionKey(Correction correction) =>
      (Correction, correction.id);
  static _Key _requestKey(StoneRequest request) => (StoneRequest, request.id);

  bool isRemoving(Feeling feeling) =>
      clearing || _removing.contains(_feelingKey(feeling));
  bool isRemovingCorrection(Correction correction) =>
      clearing || _removing.contains(_correctionKey(correction));
  bool isRemovingRequest(StoneRequest request) =>
      clearing || _removing.contains(_requestKey(request));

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

  /// Au retour d'une fiche, où j'ai pu tout changer. En cas d'échec, ce qui
  /// est affiché reste.
  Future<void> refresh() async {
    try {
      await _read();
      failed = false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _read() async {
    final catalog = await _stoneRepo.getAllStones();
    int removals;
    List<Feeling> feelings;
    List<Correction> corrections;
    List<StoneRequest> asked;
    do {
      removals = _removals;
      (feelings, corrections, asked) = await (
        _feelingRepo.getMine(),
        _correctionRepo.getMine(),
        _requestRepo.getMine(),
      ).wait;
      // Tout s'efface : ce qui est affiché est déjà le plus juste.
      if (clearing) return;
    } while (removals != _removals);
    _catalog = stonesByRequestId(catalog);
    requests = [...asked]..sort((a, b) => b.supports.compareTo(a.supports));
    final feelingsOf = <String, List<Feeling>>{};
    for (final feeling in feelings) {
      (feelingsOf[feeling.stoneId] ??= []).add(feeling);
    }
    final correctionsOf = <String, List<Correction>>{};
    for (final correction in corrections) {
      (correctionsOf[correction.stoneId] ??= []).add(correction);
    }
    stones = [
      for (final stone in catalog)
        if (feelingsOf.containsKey(stone.id) ||
            correctionsOf.containsKey(stone.id))
          (
            stone: stone,
            feelings: _ordered(
              feelingsOf[stone.id],
              (feeling) =>
                  (mine: feeling.mine, gone: feeling.gone, date: feeling.date),
            ),
            corrections: _ordered(
              correctionsOf[stone.id],
              (correction) => (
                mine: correction.mine,
                gone: correction.gone,
                date: correction.date,
              ),
            ),
          ),
    ];
  }

  static List<T> _ordered<T>(List<T>? items, _Rank Function(T) rankOf) =>
      [...?items]..sort((first, second) {
        final (a, b) = (rankOf(first), rankOf(second));
        if (a.mine != b.mine) return a.mine ? -1 : 1;
        if (a.gone != b.gone) return a.gone ? 1 : -1;
        return b.date.compareTo(a.date);
      });

  /// Supprime le ressenti que j'ai écrit, ou retire mon vote.
  Future<bool> remove(Feeling feeling) => _erase(
    _feelingKey(feeling),
    () => feeling.mine
        ? _feelingRepo.delete(feeling)
        : _feelingRepo.setVote(feeling, voted: false),
  );

  /// Supprime la correction que j'ai proposée, ou retire mon approbation.
  Future<bool> removeCorrection(Correction correction) => _erase(
    _correctionKey(correction),
    () => correction.mine
        ? _correctionRepo.delete(correction)
        : _correctionRepo.setApproval(correction, approved: false),
  );

  /// Retire mon soutien à une pierre demandée.
  Future<bool> removeRequest(StoneRequest request) =>
      _erase(_requestKey(request), () => _requestRepo.withdraw(request));

  Future<bool> _erase(_Key key, Future<void> Function() action) async {
    if (!_removing.add(key)) return true;
    notifyListeners();
    try {
      await action();
    } catch (_) {
      return false;
    } finally {
      _removing.remove(key);
      _removals++;
      notifyListeners();
    }
    stones = [
      for (final (:stone, :feelings, :corrections) in stones)
        if ((
              stone: stone,
              feelings: [
                for (final feeling in feelings)
                  if (_feelingKey(feeling) != key) feeling,
              ],
              corrections: [
                for (final correction in corrections)
                  if (_correctionKey(correction) != key) correction,
              ],
            )
            case final left
            when left.feelings.isNotEmpty || left.corrections.isNotEmpty)
          left,
    ];
    requests = [
      for (final request in requests)
        if (_requestKey(request) != key) request,
    ];
    notifyListeners();
    return true;
  }

  /// L'un après l'autre : les règles en ligne n'acceptent qu'un changement à la
  /// fois. S'arrête au premier échec ; continue si l'écran est fermé.
  Future<bool> removeAll() async {
    if (clearing) return true;
    clearing = true;
    notifyListeners();
    try {
      for (final (stone: _, :feelings, :corrections) in stones) {
        for (final feeling in feelings) {
          if (!await remove(feeling)) return false;
        }
        for (final correction in corrections) {
          if (!await removeCorrection(correction)) return false;
        }
      }
      for (final request in requests) {
        if (!await removeRequest(request)) return false;
      }
      return true;
    } finally {
      clearing = false;
      notifyListeners();
    }
  }
}
