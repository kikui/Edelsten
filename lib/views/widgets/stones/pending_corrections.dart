import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/viewmodels/pending_model.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:edelsten/views/widgets/stones/stone_corrections.dart';
import 'package:edelsten/views/widgets/stones/stone_link.dart';
import 'package:material_ui/material_ui.dart';

/// En bas de l'accueil : les corrections et les photos à approuver, sans ouvrir
/// chaque fiche. Rien si rien n'attend.
///
/// Une liste ne le construit, donc ne lit les propositions, que quand on
/// approche du bas ; il reste ensuite construit, pour qu'une approbation ne
/// disparaisse pas dès qu'on remonte.
class PendingCorrections extends StatefulWidget {
  const PendingCorrections({super.key});

  static const int shown = 3;

  @override
  State<PendingCorrections> createState() => _PendingCorrectionsState();
}

class _PendingCorrectionsState extends State<PendingCorrections>
    with AutomaticKeepAliveClientMixin {
  bool _all = false;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BaseView<PendingModel>(
      onModelReady: (model) => model.load(),
      onReturn: (model) => model.load(),
      builder: (context, model, child) => _content(model),
    );
  }

  Widget _content(PendingModel model) {
    if (model.failed) {
      return RetryMessage(
        'Propositions à approuver indisponibles.',
        onRetry: model.load,
      );
    }
    final corrections = model.corrections;
    if (corrections.isEmpty) return const SizedBox.shrink();
    final others = _all ? 0 : corrections.length - PendingCorrections.shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        const Text(
          'À approuver',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          [
            if (model.isSample)
              'Communauté d’exemple : pseudos et approbations inventés.',
            'Corrections et photos proposées. Avec ${Correction.minApprovals} '
                'approbations, elles se montrent sur la fiche.',
          ].join('\n'),
          style: CommunityPanel.small,
        ),
        const SizedBox(height: 4),
        for (final correction in corrections.take(
          _all ? corrections.length : PendingCorrections.shown,
        ))
          Column(
            key: ValueKey(correction.id),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StoneLink(model.stoneOf(correction)),
              CorrectionCard(
                stone: model.stoneOf(correction),
                correction: correction,
                model: model,
              ),
            ],
          ),
        if (others > 0)
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(14),
            ),
            onPressed: () => setState(() => _all = true),
            child: Text(
              others == 1 ? 'Voir l’autre' : 'Voir les $others autres',
            ),
          ),
      ],
    );
  }
}
