import 'dart:math';

import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:edelsten/views/widgets/stones/stone_item.dart';
import 'package:material_ui/material_ui.dart';

/// Une pierre par ligne sur un téléphone, deux ou trois quand il est couché,
/// plusieurs sur un écran large.
class StonesListViewWidget extends StatefulWidget {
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
  State<StonesListViewWidget> createState() => _StonesListViewWidgetState();
}

class _StonesListViewWidgetState extends State<StonesListViewWidget> {
  static const double _spacing = 20;

  final _scroll = ScrollController();

  /// Les pierres par ligne et la hauteur d'une ligne, à la dernière mise en page.
  (int, double)? _rows;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = StoneListItem.scaleOf(context);
    // La largeur d'une carte au plus, et la hauteur d'une ligne.
    final (double maxWidth, double extent) = isWideScreen(context)
        ? (400 * scale, 170 + 90 * scale)
        : isLowScreen(context)
        ? (300 * scale, 70 + 80 * scale)
        : (double.infinity, 110 + 90 * scale);
    // Couché, l'encoche du téléphone est sur un côté.
    final notch = MediaQuery.paddingOf(context);
    final padding = EdgeInsets.only(
      left: 20 + notch.left,
      right: 20 + notch.right,
    );
    return LayoutBuilder(
      builder: (context, space) {
        final width = space.maxWidth - padding.horizontal;
        final columns = max(1, (width / (maxWidth + _spacing)).ceil());
        _keepPlace(columns, extent, space.maxHeight);
        return GridView.builder(
          controller: _scroll,
          padding: padding,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: extent,
            crossAxisSpacing: _spacing,
          ),
          itemCount: widget.stones.length,
          itemBuilder: (context, index) => StoneListItem(
            model: widget.model,
            stone: widget.stones[index],
            onOpen: widget.onOpen,
          ),
        );
      },
    );
  }

  /// Le téléphone tourné, la première pierre visible reste en haut : au même
  /// nombre de pixels, ce serait une tout autre pierre.
  void _keepPlace(int columns, double extent, double height) {
    final before = _rows;
    _rows = (columns, extent);
    if (before == null || before == _rows || !_scroll.hasClients) return;
    final (oldColumns, oldExtent) = before;
    // Un rien de plus : la division d'une ligne entière peut tomber juste dessous.
    final row = (_scroll.offset / oldExtent + 0.001).floor();
    final last = (widget.stones.length / columns).ceil() * extent - height;
    _scroll.position.correctPixels(
      (row * oldColumns ~/ columns * extent).clamp(0, max(0, last)),
    );
  }
}
