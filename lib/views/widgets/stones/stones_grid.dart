import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/stones/stone_item.dart';
import 'package:material_ui/material_ui.dart';

class StonesGridViewWidget extends StatelessWidget {
  const StonesGridViewWidget({
    super.key,
    required this.stones,
    required this.model,
  });

  final List<Stone> stones;
  final StoneListModel model;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 300 * StoneListItem.scaleOf(context),
        crossAxisSpacing: 20,
      ),
      itemCount: stones.length,
      itemBuilder: (context, index) =>
          StoneListItem(model: model, stone: stones[index]),
    );
  }
}
