import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Un bloc d'une page qui défile, dont la hauteur peut changer tout seul : ce
/// qui le suit garde alors sa place à l'écran, au lieu de glisser sous le doigt.
class SteadySliver extends SingleChildRenderObjectWidget {
  const SteadySliver({super.key, required Widget super.child});

  @override
  RenderSliver createRenderObject(BuildContext context) => _RenderSteady();
}

class _RenderSteady extends RenderSliverToBoxAdapter {
  Size? _size;

  @override
  void performLayout() {
    super.performLayout();
    final before = _size;
    final now = _size = child!.size;
    // Une autre largeur (téléphone tourné) déplace tout de toute façon.
    if (before == null || before.width != now.width) return;
    final change = max(now.height - before.height, -constraints.scrollOffset);
    if (change != 0) geometry = SliverGeometry(scrollOffsetCorrection: change);
  }
}
