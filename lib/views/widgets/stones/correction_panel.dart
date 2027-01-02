import 'package:edelsten/core/french_date.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/source_url.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:edelsten/views/widgets/stones/credited_picture.dart';
import 'package:material_ui/material_ui.dart';

/// Une correction ou une photo proposée, avec [actions] en dessous.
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
    if (correction.adopted) {
      return correction.field == StoneField.otherNames
          ? 'Montrée sur la fiche : la recherche trouve la pierre par ce nom.'
          : 'Montrée sur la fiche.';
    }
    final missing = Correction.minApprovals - correction.approvals;
    return 'Encore $missing approbation${missing > 1 ? 's' : ''} pour se '
        'montrer sur la fiche.';
  }

  /// Ce que la fiche livrée en dit.
  String get _shipped {
    final said = correction.field.of(stone);
    if (correction.field != StoneField.otherNames) {
      return 'La fiche dit : $said';
    }
    return said.isEmpty
        ? 'La fiche n’en donne pas.'
        : 'La fiche donne déjà : $said';
  }

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white);
    return CommunityPanel(
      mine: correction.mine,
      children: [
        if (correction.gone)
          const Text(
            'Cette proposition ne se montre plus : supprimée ou signalée.',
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
          if (correction.isPicture)
            ProposedPicture(correction, stoneTitle: stone.title)
          else ...[
            Text(correction.value, style: white),
            const SizedBox(height: 6),
            Text(_shipped, style: CommunityPanel.small),
            CorrectionSource(correction),
          ],
          Text(_status, style: CommunityPanel.small),
        ],
        const SizedBox(height: 4),
        actions,
      ],
    );
  }
}

/// Une photo proposée. Celle d'un autre ne se charge qu'en appuyant : personne
/// ne l'a peut-être encore regardée. La mienne non plus une fois approuvée : la
/// fiche la montre déjà, juste au-dessus.
class ProposedPicture extends StatefulWidget {
  const ProposedPicture(this.correction, {super.key, required this.stoneTitle});

  final Correction correction;
  final String stoneTitle;

  @override
  State<ProposedPicture> createState() => _ProposedPictureState();
}

class _ProposedPictureState extends State<ProposedPicture> {
  late bool _shown = widget.correction.mine && !widget.correction.adopted;

  @override
  Widget build(BuildContext context) {
    final picture = widget.correction.picture!;
    if (_shown) return CreditedPicture(picture, stoneTitle: widget.stoneTitle);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: Colors.white10,
          ),
          icon: const Icon(Icons.image_outlined, size: 18),
          label: Text(
            widget.correction.adopted
                ? 'Voir la photo'
                : 'Voir la photo, pas encore approuvée',
          ),
          onPressed: () => setState(() => _shown = true),
        ),
        PictureCredit(picture),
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
        tooltip: correction.isPicture
            ? 'Supprimer ma photo'
            : 'Supprimer ma correction',
        color: Colors.white,
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
    ],
  );
}

/// Vrai si la personne veut bien supprimer sa correction ou sa photo.
Future<bool> confirmCorrectionLoss(
  BuildContext context,
  Correction correction,
) => confirmLoss(
  context,
  title: correction.isPicture
      ? 'Supprimer ta photo ?'
      : 'Supprimer ta correction ?',
  content: 'Elle disparaîtra de la fiche, avec ses approbations.',
  action: 'Supprimer',
);
