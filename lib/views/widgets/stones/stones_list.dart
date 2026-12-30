import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:edelsten/views/widgets/stones/stone_item.dart';
import 'package:material_ui/material_ui.dart';

/// Une pierre par ligne sur un téléphone, plusieurs sur un écran large.
class StonesListViewWidget extends StatelessWidget {
  const StonesListViewWidget({
    super.key,
    required this.stones,
    required this.model,
    required this.onOpen,
  });

  final List<Stone> stones;
  final StoneListModel model;
  final void Function(String stoneId) onOpen;

  @override
  Widget build(BuildContext context) {
    const padding = EdgeInsets.symmetric(horizontal: 20);
    final scale = StoneListItem.scaleOf(context);
    Widget item(BuildContext context, int index) =>
        StoneListItem(model: model, stone: stones[index], onOpen: onOpen);
    if (isWideScreen(context)) {
      return GridView.builder(
        padding: padding,
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 400 * scale,
          mainAxisExtent: 170 + 90 * scale,
          crossAxisSpacing: 20,
        ),
        itemCount: stones.length,
        itemBuilder: item,
      );
    }
    return ListView.builder(
      padding: padding,
      itemExtent: 110 + 90 * scale,
      itemCount: stones.length,
      itemBuilder: item,
    );
  }
}
