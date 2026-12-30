import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter/foundation.dart';

/// Des ressentis à voter, signaler ou supprimer. Les actions rendent faux en cas
/// d'échec, après avoir remis l'écran dans l'état d'avant.
abstract class FeelingListModel extends BaseModel {
  @protected
  final FeelingRepository feelingRepo = locator<FeelingRepository>();
  final Set<String> _voting = {};

  List<Feeling> feelings = const [];

  bool get isSample => feelingRepo.isSample;

  bool has(Feeling feeling) => feelings.any((other) => other.id == feeling.id);

  /// Après un vote ou une suppression, qui changent les tendances.
  @protected
  Future<void> onCounted() async {}

  Future<bool> delete(Feeling feeling) async {
    try {
      await feelingRepo.delete(feeling);
    } catch (_) {
      return false;
    }
    _remove(feeling);
    await onCounted();
    return true;
  }

  /// Signalé, il disparaît tout de suite de mon écran.
  Future<bool> report(Feeling feeling) async {
    try {
      await feelingRepo.report(feeling);
    } catch (_) {
      return false;
    }
    _remove(feeling);
    return true;
  }

  /// Visible tout de suite, sans changer l'ordre sous le doigt. Un ressenti
  /// disparu entre-temps quitte l'écran ([has]).
  Future<bool> toggleVote(Feeling feeling) async {
    // Un vote à la fois par ressenti : le second partirait d'un compte faux.
    if (feeling.mine || !_voting.add(feeling.id)) return true;
    final voted = !feeling.voted;
    _replace(feeling.withVote(voted));
    try {
      await feelingRepo.setVote(feeling, voted: voted);
      await onCounted();
      return true;
    } on GoneException {
      _remove(feeling);
      return false;
    } catch (_) {
      _replace(feeling);
      return false;
    } finally {
      _voting.remove(feeling.id);
    }
  }

  void _remove(Feeling feeling) {
    feelings = [
      for (final other in feelings)
        if (other.id != feeling.id) other,
    ];
    notifyListeners();
  }

  void _replace(Feeling feeling) {
    feelings = [
      for (final other in feelings) other.id == feeling.id ? feeling : other,
    ];
    notifyListeners();
  }
}
