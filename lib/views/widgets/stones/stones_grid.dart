import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:edelsten/views/widgets/stones/stone_item.dart';
import 'package:material_ui/material_ui.dart';

class StonesGridViewWidget extends StatelessWidget {
  const StonesGridViewWidget({
    super.key,
    required this.stones,
    required this.model,
    this.header,
  });

  final List<Stone> stones;
  final StoneListModel model;

  /// Au-dessus des pierres, et défile avec elles.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    const sides = EdgeInsets.symmetric(horizontal: 20);
    return CustomScrollView(
      slivers: [
        if (header case final header?)
          SliverPadding(
            // Sur un écran large, une colonne à lire ; la grille garde tout.
            padding: readablePadding(context, sides),
            sliver: SliverToBoxAdapter(child: header),
          ),
        SliverPadding(
          padding: sides,
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 300 * StoneListItem.scaleOf(context),
              crossAxisSpacing: 20,
            ),
            itemCount: stones.length,
            itemBuilder: (context, index) =>
                StoneListItem(model: model, stone: stones[index]),
          ),
        ),
      ],
    );
  }
}
