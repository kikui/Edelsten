import 'dart:math';

import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/common/keep_place.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:edelsten/views/widgets/stones/stone_item.dart';
import 'package:material_ui/material_ui.dart';

/// Les cartes de la liste et des favoris, à mettre dans un `CustomScrollView`.
///
/// Sur un téléphone couché, deux ou trois cartes basses par ligne, entières à
/// l'écran ; ailleurs, chaque écran a les siennes.
class StonesSliver extends StatelessWidget {
  const StonesSliver({
    super.key,
    required this.stones,
    required this.model,
    required this.maxWidth,
    this.extent,
    this.onOpen,
  });

  final List<Stone> stones;
  final StoneListModel model;

  /// La largeur d'une carte au plus.
  final double maxWidth;

  /// La hauteur d'une ligne, marge comprise ; null : des cartes carrées.
  final double? extent;
  final void Function(String stoneId)? onOpen;

  static const double _spacing = 20;

  /// Les marges de chaque côté. Couché, l'encoche du téléphone est sur l'un d'eux.
  static EdgeInsets sides(BuildContext context) {
    final notch = MediaQuery.paddingOf(context);
    return EdgeInsets.only(left: 20 + notch.left, right: 20 + notch.right);
  }

  @override
  Widget build(BuildContext context) {
    final scale = StoneListItem.scaleOf(context);
    final low = isLowScreen(context);
    final maxWidth = low ? 300 * scale : this.maxWidth;
    return SliverPadding(
      padding: sides(context),
      sliver: SliverLayoutBuilder(
        builder: (context, space) {
          final width = space.crossAxisExtent;
          final columns = max(1, (width / (maxWidth + _spacing)).ceil());
          final extent = low
              ? 70 + 80 * scale
              : this.extent ?? (width - _spacing * (columns - 1)) / columns;
          return KeepPlace(
            columns: columns,
            extent: extent,
            count: stones.length,
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisExtent: extent,
                crossAxisSpacing: _spacing,
              ),
              itemCount: stones.length,
              itemBuilder: (context, index) => StoneListItem(
                model: model,
                stone: stones[index],
                onOpen: onOpen,
              ),
            ),
          );
        },
      ),
    );
  }
}
