import 'package:flutter/rendering.dart';

/// Ce que les listes et les cadres autour de [box] en laissent voir, dans les
/// mesures de [until] (l'écran par défaut). Vide : rien.
Rect visibleArea(RenderBox box, {RenderObject? until}) {
  var area = Offset.zero & box.size;
  RenderObject child = box;
  while (child != until) {
    final parent = child.parent;
    if (parent == null) return area;
    final clip = parent.describeApproximatePaintClip(child);
    final toParent = Matrix4.identity();
    parent.applyPaintTransform(child, toParent);
    // Le cadre est donné dans les mesures du parent.
    area = MatrixUtils.transformRect(toParent, area);
    if (clip != null) area = area.intersect(clip);
    // Pas un nombre : un élément gardé en mémoire hors de sa liste.
    if (!area.isFinite || area.isEmpty) return Rect.zero;
    child = parent;
  }
  return area;
}
