import 'package:edelsten/core/french_date.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/source_url.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:material_ui/material_ui.dart';

/// Une correction à lire, avec [actions] en dessous.
class CorrectionPanel extends StatelessWidget {
  const CorrectionPanel({
    super.key,
    required this.stone,
    required this.correction,
    required this.actions,
  });

  final Stone stone;
  final Correction correction;
  final Widget actions;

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
        if (correction.gone)
          const Text(
            'Cette correction ne se montre plus : supprimée ou signalée.',
            style: CommunityPanel.small,
          )
        else ...[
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
          CorrectionSource(correction),
          Text(_status, style: CommunityPanel.small),
        ],
        const SizedBox(height: 4),
        actions,
      ],
    );
  }
}

class CorrectionSource extends StatelessWidget {
  const CorrectionSource(this.correction, {super.key});

  final Correction correction;

  @override
  Widget build(BuildContext context) => LinkLine(
    label: 'Source : ${SourceUrl.siteOf(correction.source)}',
    url: correction.source,
  );
}

/// Sous une correction que j'ai proposée : combien l'approuvent, et la
/// supprimer.
class MyCorrectionActions extends StatelessWidget {
  const MyCorrectionActions({
    super.key,
    required this.correction,
    required this.onDelete,
  });

  final Correction correction;

  /// Null : pas maintenant.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Row(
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
        onPressed: onDelete,
      ),
    ],
  );
}

/// Vrai si la personne veut bien supprimer sa correction.
Future<bool> confirmCorrectionLoss(BuildContext context) => confirmLoss(
  context,
  title: 'Supprimer ta correction ?',
  content: 'Elle disparaîtra de la fiche, avec ses approbations.',
  action: 'Supprimer',
);
