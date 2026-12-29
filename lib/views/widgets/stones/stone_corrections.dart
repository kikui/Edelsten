import 'package:edelsten/core/french_date.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/source_url.dart';
import 'package:edelsten/core/viewmodels/corrections_model.dart';
import 'package:edelsten/views/stone/correction_form_view.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:material_ui/material_ui.dart';

/// Sous une donnée de la fiche, la correction que la communauté a approuvée.
/// La donnée livrée reste au-dessus : elle seule vient d'une source relue.
class AdoptedCorrection extends StatelessWidget {
  const AdoptedCorrection(this.correction, {super.key});

  /// Null : rien à montrer.
  final Correction? correction;

  @override
  Widget build(BuildContext context) {
    final correction = this.correction;
    if (correction == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.only(left: 10),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: Colors.white54, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Selon la communauté (${correction.approvals} approbations)',
            style: CommunityPanel.small,
          ),
          Text(correction.value, style: const TextStyle(color: Colors.white)),
          _SourceLink(correction),
        ],
      ),
    );
  }
}

class _SourceLink extends StatelessWidget {
  const _SourceLink(this.correction);

  final Correction correction;

  @override
  Widget build(BuildContext context) => LinkLine(
    label: 'Source : ${SourceUrl.siteOf(correction.source)}',
    url: correction.source,
  );
}

/// En bas du résumé : proposer une correction, approuver celles des autres.
class CorrectionsSection extends StatelessWidget {
  const CorrectionsSection({
    super.key,
    required this.stone,
    required this.model,
  });

  final Stone stone;
  final CorrectionsModel model;

  void _propose(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => CorrectionFormView(stone: stone, model: model),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Corrections proposées',
          style: TextStyle(
            color: Theme.of(context).colorScheme.secondary,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 8),
        if (model.loading)
          const Center(child: CircularProgressIndicator())
        else if (model.failed)
          RetryMessage('Corrections indisponibles.', onRetry: model.retry)
        else ...[
          Text(
            [
              if (model.isSample)
                'Communauté d’exemple : pseudos et approbations inventés.',
              'Avec ${Correction.minApprovals} approbations, une correction se '
                  'montre sur la fiche.',
            ].join('\n'),
            style: CommunityPanel.small,
          ),
          const SizedBox(height: 12),
          for (final correction in model.corrections)
            CorrectionCard(
              key: ValueKey(correction.id),
              stone: stone,
              correction: correction,
              model: model,
            ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white54),
              padding: const EdgeInsets.all(14),
            ),
            icon: const Icon(Icons.edit_note),
            label: const Text('Proposer une correction'),
            onPressed: () => _propose(context),
          ),
        ],
      ],
    );
  }
}

class CorrectionCard extends StatelessWidget {
  const CorrectionCard({
    super.key,
    required this.stone,
    required this.correction,
    required this.model,
  });

  final Stone stone;
  final Correction correction;
  final CorrectionsModel model;

  static void _say(ScaffoldMessengerState messenger, String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));

  Future<void> _approve(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await model.toggleApproval(correction)) {
      _say(messenger, 'Approbation non enregistrée, réessaye.');
    }
  }

  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmLoss(
      context,
      title: 'Supprimer ta correction ?',
      content: 'Elle disparaîtra de la fiche, avec ses approbations.',
      action: 'Supprimer',
    );
    if (confirmed && !await model.delete(correction)) {
      _say(messenger, 'Suppression impossible, réessaye.');
    }
  }

  Future<void> _report(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmLoss(
      context,
      title: 'Signaler cette correction ?',
      content:
          'Insulte, publicité, information inventée… Tu ne la verras plus. '
          'Signalée par ${Feeling.maxReports} personnes, elle est masquée pour '
          'tout le monde.',
      action: 'Signaler',
      keep: 'Annuler',
    );
    if (!confirmed) return;
    _say(
      messenger,
      await model.report(correction)
          ? 'Correction signalée, merci.'
          : 'Signalement impossible, réessaye.',
    );
  }

  String get _status {
    if (correction.hidden) {
      return 'Masquée après ${Feeling.maxReports} signalements : personne '
          'd’autre ne la voit.';
    }
    if (correction.adopted) return 'Montrée sur la fiche.';
    final missing = Correction.minApprovals - correction.approvals;
    return 'Encore $missing approbation${missing > 1 ? 's' : ''} pour se '
        'montrer sur la fiche.';
  }

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white);
    return CommunityPanel(
      mine: correction.mine,
      children: [
        Text(
          '${correction.author}${correction.mine ? ' (toi)' : ''}, '
          'le ${frenchDate(correction.date)}',
          style: CommunityPanel.small,
        ),
        const SizedBox(height: 8),
        Text(
          correction.field.label,
          style: white.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(correction.value, style: white),
        const SizedBox(height: 6),
        Text(
          'La fiche dit : ${correction.field.of(stone)}',
          style: CommunityPanel.small,
        ),
        _SourceLink(correction),
        Text(_status, style: CommunityPanel.small),
        const SizedBox(height: 4),
        correction.mine ? _myActions(context) : _othersActions(context),
      ],
    );
  }

  Widget _myActions(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(switch (correction.approvals) {
          0 => 'Pas encore d’approbation',
          1 => 'Approuvée par 1 personne',
          final approvals => 'Approuvée par $approvals personnes',
        }, style: CommunityPanel.small),
      ),
      IconButton(
        tooltip: 'Supprimer ma correction',
        color: Colors.white,
        icon: const Icon(Icons.delete_outline),
        onPressed: () => _delete(context),
      ),
    ],
  );

  Widget _othersActions(BuildContext context) => Row(
    children: [
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            toggled: correction.approved,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: correction.approved
                    ? Theme.of(context).colorScheme.secondary
                    : Colors.white10,
              ),
              icon: Icon(
                correction.approved ? Icons.check : Icons.add,
                size: 18,
              ),
              label: Text('J’approuve (${correction.approvals})'),
              onPressed: () => _approve(context),
            ),
          ),
        ),
      ),
      IconButton(
        tooltip: 'Signaler cette correction',
        color: Colors.white70,
        icon: const Icon(Icons.flag_outlined),
        onPressed: () => _report(context),
      ),
    ],
  );
}
