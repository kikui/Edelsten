import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/stones/stone_item.dart';
import 'package:material_ui/material_ui.dart';

class StonesListViewWidget extends StatelessWidget {
  const StonesListViewWidget({
    super.key,
    required this.stones,
    required this.model,
  });

  final List<Stone> stones;
  final StoneListModel model;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemExtent: 110 + 90 * StoneListItem.scaleOf(context),
      itemCount: stones.length,
      itemBuilder: (context, index) =>
          StoneListItem(model: model, stone: stones[index]),
    );
  }
}
