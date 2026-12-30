import 'package:edelsten/core/viewmodels/latest_feelings_model.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:edelsten/views/widgets/stones/stone_feelings.dart';
import 'package:edelsten/views/widgets/stones/stone_link.dart';
import 'package:material_ui/material_ui.dart';

/// Sur l'accueil : les derniers ressentis écrits, à voter sans ouvrir chaque
/// fiche. Rien si personne n'a écrit.
///
/// Une liste ne le construit, donc ne lit, que quand on en approche ; il reste
/// ensuite construit, pour qu'un vote ne disparaisse pas dès qu'on remonte.
class LatestFeelings extends StatefulWidget {
  const LatestFeelings({super.key, required this.notice});

  /// Rappeler ce que sont ces ressentis, si rien ne l'a dit au-dessus.
  final bool notice;

  @override
  State<LatestFeelings> createState() => _LatestFeelingsState();
}

class _LatestFeelingsState extends State<LatestFeelings>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BaseView<LatestFeelingsModel>(
      onModelReady: (model) => model.load(),
      onReturn: (model) => model.load(),
      builder: (context, model, child) => _content(model),
    );
  }

  Widget _content(LatestFeelingsModel model) {
    if (!model.loaded) {
      // Haut comme l'écran : sans cette place, ce qui suit remonterait et serait
      // lu pour rien.
      return SizedBox(
        height: MediaQuery.sizeOf(context).height,
        child: const Align(alignment: Alignment.topCenter, child: Loading()),
      );
    }
    if (model.failed) {
      return RetryMessage(
        'Derniers ressentis indisponibles.',
        online: !model.isSample,
        reassuring: false,
        onRetry: model.load,
      );
    }
    if (model.feelings.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        const Heading('Les derniers ressentis'),
        const SizedBox(height: 4),
        FirstItems(
          more: (others) => others == 1
              ? 'Voir l’autre ressenti'
              : 'Voir les $others autres ressentis',
          children: [
            for (final feeling in model.feelings)
              Column(
                key: ValueKey(feeling.id),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StoneLink(model.stoneOf(feeling)),
                  FeelingCard(feeling: feeling, model: model),
                ],
              ),
          ],
        ),
        if (widget.notice) CommunityNotice(isSample: model.isSample),
      ],
    );
  }
}
