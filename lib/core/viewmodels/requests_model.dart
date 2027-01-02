import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/request_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';

/// Ce qu'une action a donné. [hidden] : la demande a été masquée par les
/// signalements, ou je l'ai signalée ; réessayer n'y changera rien.
enum RequestOutcome { done, hidden, failed }

/// Les pierres demandées, les plus soutenues d'abord, puis les plus récentes.
class RequestsModel extends BaseModel {
  final RequestRepository _requestRepo = locator<RequestRepository>();
  final StoneRepository _stoneRepo = locator<StoneRepository>();
  final Set<String> _changing = {};

  Map<String, Stone> _stones = const {};
  List<StoneRequest> requests = const [];
  bool failed = false;

  bool get isSample => _requestRepo.isSample;

  /// Vrai si j'en demande déjà autant que permis.
  bool get full =>
      requests.where((request) => request.supported).length >=
      StoneRequest.maxSupported;

  /// La pierre du catalogue à ce nom, ou null.
  Stone? stoneNamed(String name) => _stones[StoneRequest.idOf(name)];

  /// La demande déjà à l'écran à ce nom, ou null.
  StoneRequest? requestNamed(String name) {
    final id = StoneRequest.idOf(name);
    return requests.where((request) => request.id == id).firstOrNull;
  }

  Future<void> load() async {
    failed = false;
    setState(ViewState.busy);
    try {
      _stones = stonesByRequestId(await _stoneRepo.getAllStones());
      requests =
          [
            for (final request in await _requestRepo.getRequests())
              // Entrée au catalogue depuis : seuls ceux qui l'ont demandée ont
              // encore à le savoir.
              if (request.supported || !_stones.containsKey(request.id))
                request,
          ]..sort((a, b) {
            final bySupports = b.supports.compareTo(a.supports);
            return bySupports != 0 ? bySupports : b.date.compareTo(a.date);
          });
    } catch (_) {
      failed = true;
    }
    setState(ViewState.idle);
  }

  /// Demande une pierre ; déjà demandée, la soutient.
  Future<RequestOutcome> ask(String name) => _change(
    StoneRequest.idOf(name),
    () async => _put(await _requestRepo.support(name)),
  );

  /// Visible tout de suite, sans changer l'ordre sous le doigt.
  Future<RequestOutcome> toggle(StoneRequest request) async {
    if (_changing.contains(request.id)) return RequestOutcome.done;
    final changed = request.withSupport(!request.supported);
    _put(changed);
    final outcome = await _change(request.id, () async {
      if (changed.supported) {
        _put(await _requestRepo.support(request.name));
      } else {
        await _requestRepo.withdraw(request);
        // Plus personne ne la demande : elle n'existe plus.
        if (changed.supports == 0) _remove(request.id);
      }
    });
    if (outcome == RequestOutcome.failed) _put(request);
    return outcome;
  }

  /// Signalée, elle disparaît tout de suite de mon écran.
  Future<RequestOutcome> report(StoneRequest request) =>
      _change(request.id, () async {
        await _requestRepo.report(request);
        _remove(request.id);
      });

  Future<RequestOutcome> _change(
    String id,
    Future<void> Function() action,
  ) async {
    // Un à la fois par demande : le second partirait d'un compte faux.
    if (!_changing.add(id)) return RequestOutcome.done;
    try {
      await action();
      return RequestOutcome.done;
    } on GoneException {
      _remove(id);
      return RequestOutcome.hidden;
    } catch (_) {
      return RequestOutcome.failed;
    } finally {
      _changing.remove(id);
    }
  }

  /// À sa place ; nouvelle, en tête, pour qu'on la voie.
  void _put(StoneRequest request) {
    final known = requests.any((other) => other.id == request.id);
    requests = [
      if (!known) request,
      for (final other in requests) other.id == request.id ? request : other,
    ];
    notifyListeners();
  }

  void _remove(String id) {
    requests = [
      for (final other in requests)
        if (other.id != id) other,
    ];
    notifyListeners();
  }
}

/// Le catalogue, par identifiant de demande. Un titre l'emporte sur l'autre nom
/// d'une autre pierre.
Map<String, Stone> stonesByRequestId(List<Stone> stones) => {
  for (final stone in stones.reversed)
    for (final id in StoneRequest.idsFor(stone)) id: stone,
  for (final stone in stones) StoneRequest.idOf(stone.title): stone,
};
