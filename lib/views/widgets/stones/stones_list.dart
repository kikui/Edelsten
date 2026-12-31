import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:edelsten/views/widgets/stones/stone_item.dart';
import 'package:edelsten/views/widgets/stones/stones_sliver.dart';
import 'package:material_ui/material_ui.dart';

/// Une pierre par ligne sur un téléphone, deux ou trois quand il est couché,
/// plusieurs sur un écran large.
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
    final scale = StoneListItem.scaleOf(context);
    final wide = isWideScreen(context);
    return CustomScrollView(
      slivers: [
        StonesSliver(
          stones: stones,
          model: model,
          maxWidth: wide ? 400 * scale : double.infinity,
          extent: wide ? 170 + 90 * scale : 110 + 90 * scale,
          onOpen: onOpen,
        ),
      ],
    );
  }
}
