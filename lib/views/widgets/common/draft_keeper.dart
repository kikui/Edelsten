import 'dart:convert';

import 'package:edelsten/core/repositories/draft_repository.dart';
import 'package:edelsten/core/services/daily_quota.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/views/widgets/common/confirm_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Un formulaire à publier. Offre gratuite épuisée, il faut attendre des
/// heures : ce qui est rempli se garde alors sur l'appareil, et revient à la
/// prochaine ouverture, jusqu'à être publié ou effacé.
mixin DraftKeeper<T extends StatefulWidget> on State<T> {
  final DraftRepository _drafts = locator<DraftRepository>();

  /// Le formulaire et sa pierre.
  String get draftId;

  /// Ce qui est rempli, en valeurs simples, toujours dans le même ordre.
  Map<String, dynamic> get draft;

  /// Remet dans le formulaire ce que [draft] avait donné.
  void fill(Map<String, dynamic> draft);

  late final String _blank;

  /// Ce qui est gardé sur l'appareil, ou null.
  String? _kept;

  String get _filled => jsonEncode(draft);

  /// Vrai si partir maintenant ne perd rien.
  bool get isKept => _kept != null && _kept == _filled;

  @override
  void initState() {
    super.initState();
    _blank = _filled;
    _restore();
  }

  Future<void> _restore() async {
    try {
      final found = await _drafts.read(draftId);
      // Déjà touché entre-temps : ce que je tape l'emporte.
      if (found == null || !mounted || _filled != _blank) return;
      setState(() {
        fill(found);
        _kept = _filled;
      });
    } catch (_) {
      // Sans stockage, ou d'une autre version : le formulaire reste vide.
    }
  }

  /// Après un échec : garde ce qui est rempli si l'offre du jour est épuisée.
  Future<void> keepDraft() async {
    if (locator<DailyQuota>().backAt == null) return;
    final filled = draft;
    try {
      await _drafts.save(draftId, filled);
      _kept = jsonEncode(filled);
    } catch (_) {
      // Rien n'est promis : le formulaire garde tout tant qu'il est ouvert.
    }
  }

  /// Une fois publié, ou si je n'en veux plus.
  Future<void> dropDraft() async {
    if (_kept == null) return;
    try {
      await _drafts.remove(draftId);
      _kept = null;
    } catch (_) {}
  }

  /// En tête du formulaire, tant qu'un brouillon est gardé.
  Widget get draftNotice {
    if (_kept == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Brouillon gardé sur cet appareil : tu le retrouveras ici, même '
            'après avoir quitté l’appli.',
          ),
          TextButton(
            onPressed: _askToErase,
            child: const Text('Effacer le brouillon'),
          ),
        ],
      ),
    );
  }

  Future<void> _askToErase() async {
    final confirmed = await confirmLoss(
      context,
      title: 'Effacer le brouillon ?',
      content: 'Ce que tu as rempli sera perdu.',
      action: 'Effacer',
    );
    if (!confirmed) return;
    await dropDraft();
    if (!mounted || _kept != null) return;
    setState(() => fill(jsonDecode(_blank) as Map<String, dynamic>));
  }
}
