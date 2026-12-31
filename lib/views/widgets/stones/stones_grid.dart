import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:edelsten/views/widgets/stones/stone_item.dart';
import 'package:edelsten/views/widgets/stones/stones_sliver.dart';
import 'package:material_ui/material_ui.dart';

/// Des cartes carrées, sauf sur un téléphone couché, où elles seraient coupées.
class StonesGridViewWidget extends StatelessWidget {
  const StonesGridViewWidget({
    super.key,
    required this.stones,
    required this.model,
    this.header,
  });

  final List<Stone> stones;
  final StoneListModel model;

  /// Au-dessus des pierres, et défile avec elles. Sur un téléphone couché, il
  /// prendrait tout l'écran : il passe dessous.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    final low = isLowScreen(context);
    final summary = header == null
        ? null
        : SliverPadding(
            key: const ValueKey('header'),
            // Sur un écran large, une colonne à lire ; la grille garde tout.
            padding: readablePadding(context, StonesSliver.sides(context)),
            sliver: SliverToBoxAdapter(child: header),
          );
    return CustomScrollView(
      slivers: [
        if (!low) ?summary,
        StonesSliver(
          // Garde sa place quand le résumé passe de l'autre côté.
          key: const ValueKey('stones'),
          stones: stones,
          model: model,
          maxWidth: 300 * StoneListItem.scaleOf(context),
        ),
        if (low) ?summary,
      ],
    );
  }
}
