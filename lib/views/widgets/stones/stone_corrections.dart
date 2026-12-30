import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/viewmodels/correction_list_model.dart';
import 'package:edelsten/core/viewmodels/corrections_model.dart';
import 'package:edelsten/views/stone/correction_form_view.dart';
import 'package:edelsten/views/stone/picture_form_view.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:edelsten/views/widgets/stones/correction_panel.dart';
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
          CorrectionSource(correction),
        ],
      ),
    );
  }
}

/// En bas du résumé, les corrections ; en bas des photos, celles proposées : en
/// proposer une, approuver celles des autres.
class CorrectionsSection extends StatelessWidget {
  const CorrectionsSection({
    super.key,
    required this.stone,
    required this.model,
    this.pictures = false,
  });

  final Stone stone;
  final CorrectionsModel model;

  /// Vrai : les photos ; faux : les corrections des données.
  final bool pictures;

  void _propose(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => pictures
            ? PictureFormView(stone: stone, model: model)
            : CorrectionFormView(stone: stone, model: model),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Une par personne, comme pour une donnée.
    final full = pictures && model.hasMine(StoneField.picture);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(
          pictures ? 'Photos proposées' : 'Corrections proposées',
          style: TextStyle(
            color: Theme.of(context).colorScheme.secondary,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 8),
        if (model.loading)
          const Loading()
        else if (model.failed)
          RetryMessage(
            pictures
                ? 'Photos proposées indisponibles.'
                : 'Corrections indisponibles.',
            online: !model.isSample,
            onRetry: model.retry,
          )
        else ...[
          Text(
            [
              if (model.isSample)
                'Communauté d’exemple : pseudos et approbations inventés.',
              'Avec ${Correction.minApprovals} approbations, une '
                  '${pictures ? 'photo' : 'correction'} se montre sur la fiche.',
              if (full)
                'Une photo par personne : supprime la tienne pour en proposer '
                    'une autre.',
            ].join('\n'),
            style: CommunityPanel.small,
          ),
          const SizedBox(height: 12),
          for (final correction in pictures ? model.pictures : model.facts)
            CorrectionCard(
              key: ValueKey(correction.id),
              stone: stone,
              correction: correction,
              model: model,
            ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white54,
              side: const BorderSide(color: Colors.white54),
              padding: const EdgeInsets.all(14),
            ),
            icon: Icon(
              pictures ? Icons.add_photo_alternate_outlined : Icons.edit_note,
            ),
            label: Text(
              pictures ? 'Proposer une photo' : 'Proposer une correction',
            ),
            onPressed: full ? null : () => _propose(context),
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
  final CorrectionListModel model;

  static void _say(ScaffoldMessengerState messenger, String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));

  String get _reportLabel => correction.isPicture
      ? 'Signaler cette photo'
      : 'Signaler cette correction';

  Future<void> _approve(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await model.toggleApproval(correction)) {
      _say(
        messenger,
        model.has(correction)
            ? failureText(
                'Approbation non enregistrée',
                isSample: model.isSample,
              )
            : 'Cette proposition vient d’être supprimée ou masquée.',
      );
    }
  }

  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await confirmCorrectionLoss(context, correction) &&
        !await model.delete(correction)) {
      _say(
        messenger,
        failureText('Suppression impossible', isSample: model.isSample),
      );
    }
  }

  Future<void> _report(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmLoss(
      context,
      title: '$_reportLabel ?',
      content:
          '${correction.isPicture ? 'Image choquante, autre pierre, mauvais crédit' : 'Insulte, publicité, information inventée'}'
          '… Tu ne la verras plus. '
          'Signalée par ${Feeling.maxReports} personnes, elle est masquée pour '
          'tout le monde.',
      action: 'Signaler',
      keep: 'Annuler',
    );
    if (!confirmed) return;
    _say(
      messenger,
      await model.report(correction)
          ? '${correction.isPicture ? 'Photo' : 'Correction'} signalée, merci.'
          : failureText('Signalement impossible', isSample: model.isSample),
    );
  }

  @override
  Widget build(BuildContext context) => CorrectionPanel(
    stone: stone,
    correction: correction,
    actions: correction.mine
        ? MyCorrectionActions(
            correction: correction,
            onDelete: () => _delete(context),
          )
        : _othersActions(context),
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
                foregroundColor: correction.approved
                    ? Theme.of(context).colorScheme.onSecondary
                    : Colors.white,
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
        tooltip: _reportLabel,
        color: Palette.soft,
        icon: const Icon(Icons.flag_outlined),
        onPressed: () => _report(context),
      ),
    ],
  );
}
