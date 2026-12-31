import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Autour d'une grille qui défile, la dernière de sa page : le téléphone tourné,
/// la première case visible reste en haut. Au même nombre de pixels, ce serait
/// une tout autre case.
class KeepPlace extends SingleChildRenderObjectWidget {
  const KeepPlace({
    super.key,
    required this.columns,
    required this.extent,
    required this.count,
    required Widget sliver,
  }) : super(child: sliver);

  /// Les cases par ligne, la hauteur d'une ligne, et les cases en tout.
  final int columns;
  final double extent;
  final int count;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderKeepPlace(columns, extent, count);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderKeepPlace).update(columns, extent, count);
}

class _RenderKeepPlace extends RenderProxySliver {
  _RenderKeepPlace(this._columns, this._extent, this._count);

  int _columns;
  double _extent;
  int _count;

  /// À la dernière mise en page : les cases par ligne, la hauteur d'une ligne,
  /// et celle de ce qui précède la grille.
  (int, double, double)? _last;

  /// La case remise en haut, et où, pour y revenir tant qu'on ne défile pas :
  /// sinon, d'un arrondi à l'autre, on remonterait à chaque tour.
  (int, double)? _kept;

  void update(int columns, double extent, int count) {
    if ((columns, extent, count) == (_columns, _extent, _count)) return;
    _columns = columns;
    _extent = extent;
    _count = count;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final viewport = RenderAbstractViewport.of(this) as RenderViewportBase;
    final before = constraints.precedingScrollExtent;
    final pixels = viewport.offset.pixels;
    final last = _last;
    _last = (_columns, _extent, before);
    if (last != null && (last.$1 != _columns || last.$2 != _extent)) {
      final scrolled = pixels - before;
      final target = _target(last.$1, last.$2, pixels - last.$3, scrolled);
      if ((target - scrolled).abs() > precisionErrorTolerance) {
        geometry = SliverGeometry(scrollOffsetCorrection: target - scrolled);
        return;
      }
    }
    super.performLayout();
  }

  /// Où mettre le haut de l'écran, compté depuis le début de la grille :
  /// [offset] avant de tourner, avec [columns] et [extent], et [scrolled] si on
  /// ne fait rien.
  double _target(int columns, double extent, double offset, double scrolled) {
    // On lisait ce qui précède la grille : ne pas la faire défiler.
    if (offset <= 0) return min(scrolled, 0);
    final double wanted;
    if (columns == _columns) {
      wanted = offset / extent * _extent;
    } else {
      final kept = _kept;
      final first = kept != null && (kept.$2 - offset).abs() < 1
          ? kept.$1
          // Un rien de plus : une ligne entière peut tomber juste dessous.
          : (offset / extent + 0.001).floor() * columns;
      wanted = first ~/ _columns * _extent;
      _kept = (first, _clamp(wanted));
    }
    return _clamp(wanted);
  }

  double _clamp(double offset) {
    final end = (_count / _columns).ceil() * _extent;
    return offset.clamp(0, max(0, end - constraints.viewportMainAxisExtent));
  }
}
