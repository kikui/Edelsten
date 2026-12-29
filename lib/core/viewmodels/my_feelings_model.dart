import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';

/// Une pierre, le ressenti que j'y ai écrit et ceux que j'y ai votés.
typedef MyStone = ({Stone stone, List<Feeling> feelings});

/// Tout ce que j'ai écrit et voté, pierre par pierre. Les actions rendent faux
/// en cas d'échec ; l'écran garde alors ce qui n'a pas été effacé.
class MyFeelingsModel extends BaseModel {
  final FeelingRepository _feelingRepo = locator<FeelingRepository>();
  final StoneRepository _stoneRepo = locator<StoneRepository>();

  /// Dans l'ordre du catalogue ; sur chacune, le mien d'abord, puis les votés
  /// du plus récent au plus ancien, ceux qui ne se montrent plus à la fin.
  List<MyStone> stones = const [];
  bool failed = false;

  /// Vrai pendant [removeAll].
  bool clearing = false;

  final Set<String> _removing = {};

  /// Change à chaque effacement : une lecture commencée avant est périmée.
  int _removals = 0;

  bool get isSample => _feelingRepo.isSample;

  Iterable<Feeling> get _all => stones.expand((stone) => stone.feelings);
  int get written => _all.where((feeling) => feeling.mine).length;
  int get voted => _all.where((feeling) => !feeling.mine).length;

  bool isRemoving(Feeling feeling) =>
      clearing || _removing.contains(feeling.id);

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

  /// Au retour d'une fiche, où j'ai pu écrire ou voter. En cas d'échec, ce qui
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
    List<Feeling> mine;
    do {
      removals = _removals;
      mine = await _feelingRepo.getMine();
      // Tout s'efface : ce qui est affiché est déjà le plus juste.
      if (clearing) return;
    } while (removals != _removals);
    final byStone = <String, List<Feeling>>{};
    for (final feeling in mine) {
      (byStone[feeling.stoneId] ??= []).add(feeling);
    }
    stones = [
      for (final stone in catalog)
        if (byStone[stone.id] case final feelings?)
          (stone: stone, feelings: feelings..sort(_compare)),
    ];
  }

  static int _compare(Feeling a, Feeling b) {
    if (a.mine != b.mine) return a.mine ? -1 : 1;
    if (a.gone != b.gone) return a.gone ? 1 : -1;
    return b.date.compareTo(a.date);
  }

  /// Supprime le ressenti que j'ai écrit, ou retire mon vote.
  Future<bool> remove(Feeling feeling) async {
    if (!_removing.add(feeling.id)) return true;
    notifyListeners();
    try {
      await (feeling.mine
          ? _feelingRepo.delete(feeling)
          : _feelingRepo.setVote(feeling, voted: false));
    } catch (_) {
      return false;
    } finally {
      _removing.remove(feeling.id);
      _removals++;
      notifyListeners();
    }
    stones = [
      for (final (:stone, :feelings) in stones)
        if ([
              for (final other in feelings)
                if (other.id != feeling.id) other,
            ]
            case final left when left.isNotEmpty)
          (stone: stone, feelings: left),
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
      for (final feeling in _all.toList()) {
        if (!await remove(feeling)) return false;
      }
      return true;
    } finally {
      clearing = false;
      notifyListeners();
    }
  }
}
