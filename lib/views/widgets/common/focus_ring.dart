import 'dart:math';

import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:edelsten/views/widgets/common/visible_area.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Entoure ce que le clavier a choisi, où que ce soit dans [child]. Un seul
/// contour pour toute l'appli : aucun bouton n'a le sien à prévoir. Apparaît à
/// la première touche de déplacement, part au premier appui (doigt ou souris).
/// Ramène aussi à l'écran ce qui est choisi plus haut ou plus bas.
class FocusRing extends StatefulWidget {
  const FocusRing({super.key, required this.child});

  final Widget child;

  @override
  State<FocusRing> createState() => FocusRingState();
}

class FocusRingState extends State<FocusRing> {
  static final Set<LogicalKeyboardKey> _moves = {
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
  };

  final GlobalKey _canvas = GlobalKey();
  final ValueNotifier<Rect?> _area = ValueNotifier(null);
  bool _keyboard = false;
  bool _reveal = false;

  /// Ce qui est entouré à l'écran, ou null.
  @visibleForTesting
  Rect? get area => _area.value;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    FocusManager.instance.addListener(_onChoice);
    _followNextFrame();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    FocusManager.instance.removeListener(_onChoice);
    _area.dispose();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent && _moves.contains(event.logicalKey)) {
      _keyboard = true;
      _refresh();
    }
    return false;
  }

  void _onPointer(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    _keyboard = false;
    _refresh();
  }

  void _onChoice() {
    _reveal = _keyboard;
    _refresh();
  }

  void _refresh() => SchedulerBinding.instance.scheduleFrame();

  /// Mesuré après chaque image, sans en demander : le contour suit ainsi un
  /// défilement ou une page qui glisse.
  void _followNextFrame() =>
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_reveal) _show();
        _area.value = _measure();
        _followNextFrame();
      });

  /// Flutter ne fait défiler que dans le sens de Tab : ce qui est de l'autre
  /// côté (retour au début, page défilée entre-temps) resterait caché.
  void _show() {
    _reveal = false;
    final node = FocusManager.instance.primaryFocus;
    final context = node?.context;
    if (node is FocusScopeNode || context == null || !context.mounted) return;
    for (final edge in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      Scrollable.ensureVisible(context, alignmentPolicy: edge);
    }
  }

  Rect? _measure() {
    final node = FocusManager.instance.primaryFocus;
    final context = node?.context;
    // Une page sans élément choisi : rien à entourer.
    if (!_keyboard || node is FocusScopeNode || context == null) return null;
    if (!context.mounted) return null;
    final canvas = _canvas.currentContext?.findRenderObject();
    final box = _frameOf(context).findRenderObject();
    if (canvas == null || box is! RenderBox) return null;
    if (!box.attached || !box.hasSize) return null;
    final toCanvas = canvas.getTransformTo(null)..invert();
    final area = MatrixUtils.transformRect(toCanvas, visibleArea(box));
    return area.shortestSide < 1 ? null : area;
  }

  /// Pour un champ, son cadre entier plutôt que ses lettres.
  static BuildContext _frameOf(BuildContext focused) {
    var frame = focused;
    if (focused.findAncestorWidgetOfExactType<EditableText>() == null) {
      return frame;
    }
    focused.visitAncestorElements((ancestor) {
      if (ancestor.widget is InputDecorator) frame = ancestor;
      return ancestor.widget is! TextField;
    });
    return frame;
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(key: _canvas, painter: _Ring(_area)),
          ),
        ),
      ),
    ],
  );
}

/// Blanc entre deux traits bleu nuit : l'un des deux se voit sur tout fond.
class _Ring extends CustomPainter {
  _Ring(this.area) : super(repaint: area);

  final ValueNotifier<Rect?> area;

  static const double _width = 3;
  static const double _edge = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final around = area.value
        ?.inflate(_width)
        .intersect((Offset.zero & size).deflate(_width / 2 + _edge));
    if (around == null || around.isEmpty) return;
    final shape = RRect.fromRectAndRadius(
      around,
      Radius.circular(min(10, around.shortestSide / 2)),
    );
    final stroke = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawRRect(
        shape,
        stroke
          ..color = Palette.night
          ..strokeWidth = _width + 2 * _edge,
      )
      ..drawRRect(
        shape,
        stroke
          ..color = Colors.white
          ..strokeWidth = _width,
      );
  }

  @override
  bool shouldRepaint(_Ring oldDelegate) => oldDelegate.area != area;
}
