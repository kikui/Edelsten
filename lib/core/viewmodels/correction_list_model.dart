import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter/foundation.dart';

/// Des corrections et des photos à approuver, signaler ou supprimer. Les
/// actions rendent faux en cas d'échec, après avoir remis l'écran dans l'état
/// d'avant.
abstract class CorrectionListModel extends BaseModel {
  @protected
  final CorrectionRepository correctionRepo = locator<CorrectionRepository>();
  final Set<String> _approving = {};

  List<Correction> corrections = const [];

  bool get isSample => correctionRepo.isSample;

  Future<bool> delete(Correction correction) =>
      _removeAfter(correction, correctionRepo.delete);

  /// Signalée, elle disparaît tout de suite de mon écran.
  Future<bool> report(Correction correction) =>
      _removeAfter(correction, correctionRepo.report);

  Future<bool> _removeAfter(
    Correction correction,
    Future<void> Function(Correction) action,
  ) async {
    try {
      await action(correction);
    } catch (_) {
      return false;
    }
    _remove(correction);
    return true;
  }

  bool has(Correction correction) =>
      corrections.any((other) => other.id == correction.id);

  void _remove(Correction correction) {
    corrections = [
      for (final other in corrections)
        if (other.id != correction.id) other,
    ];
    notifyListeners();
  }

  /// Visible tout de suite, sans changer l'ordre sous le doigt. Une correction
  /// disparue entre-temps quitte l'écran ([has]).
  Future<bool> toggleApproval(Correction correction) async {
    // Une à la fois par correction : la seconde partirait d'un compte faux.
    if (correction.mine || !_approving.add(correction.id)) return true;
    final approved = !correction.approved;
    _replace(correction.withApproval(approved));
    try {
      await correctionRepo.setApproval(correction, approved: approved);
      return true;
    } on GoneException {
      _remove(correction);
      return false;
    } catch (_) {
      _replace(correction);
      return false;
    } finally {
      _approving.remove(correction.id);
    }
  }

  void _replace(Correction correction) {
    corrections = [
      for (final other in corrections)
        other.id == correction.id ? correction : other,
    ];
    notifyListeners();
  }
}
