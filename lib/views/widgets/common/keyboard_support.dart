import 'package:edelsten/views/widgets/common/focus_ring.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Chaque liste se parcourt en entier avant ce qui l'entoure : sinon un bouton
/// fixe sous elle passerait avant ce qu'elle n'a pas encore montré.
class KeyboardScrollBehavior extends MaterialScrollBehavior {
  const KeyboardScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => super.buildOverscrollIndicator(
    context,
    FocusTraversalGroup(child: child),
    details,
  );
}

/// Tout ce qu'il faut pour se passer de souris, posé une fois autour de l'appli :
/// - ce qui est choisi est entouré ([FocusRing]) ;
/// - Échap ferme un formulaire plein écran, comme sa croix (Flutter le fait
///   déjà pour les questions et les filtres) ;
/// - les flèches, Page, Début et Fin font défiler la page même si rien n'y est
///   choisi : un texte sans bouton serait sinon illisible jusqu'au bout.
class KeyboardSupport extends StatelessWidget {
  const KeyboardSupport({super.key, required this.child});

  final Widget child;

  static const double _line = 60;

  static KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final focused = FocusManager.instance.primaryFocus?.context;
    final keys = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        focused == null ||
        keys.isControlPressed ||
        keys.isShiftPressed ||
        keys.isAltPressed ||
        keys.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final route = ModalRoute.of(focused);
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (route is! PageRoute || !route.fullscreenDialog) {
        return KeyEventResult.ignored;
      }
      // Touche gardée enfoncée : une seule fermeture.
      if (event is KeyDownEvent) Navigator.maybePop(focused);
      return KeyEventResult.handled;
    }
    // Dans un champ, ces touches déplacent le curseur.
    if (focused.findAncestorWidgetOfExactType<EditableText>() != null) {
      return KeyEventResult.ignored;
    }
    final target = _targets[event.logicalKey];
    if (target == null) return KeyEventResult.ignored;
    final position =
        _listAround(focused) ?? _mainList(route?.subtreeContext ?? focused);
    if (position == null) return KeyEventResult.ignored;
    position.moveTo(
      target(position)
          .clamp(position.minScrollExtent, position.maxScrollExtent),
      duration: const Duration(milliseconds: 100),
    );
    return KeyEventResult.handled;
  }

  static final Map<LogicalKeyboardKey, double Function(ScrollPosition)>
  _targets = {
    LogicalKeyboardKey.arrowUp: (list) => list.pixels - _line,
    LogicalKeyboardKey.arrowDown: (list) => list.pixels + _line,
    LogicalKeyboardKey.pageUp: (list) =>
        list.pixels - list.viewportDimension * 0.8,
    LogicalKeyboardKey.pageDown: (list) =>
        list.pixels + list.viewportDimension * 0.8,
    LogicalKeyboardKey.home: (list) => list.minScrollExtent,
    LogicalKeyboardKey.end: (list) => list.maxScrollExtent,
  };

  static ScrollPosition? _scrolling(ScrollableState list) =>
      axisDirectionToAxis(list.axisDirection) == Axis.vertical &&
          list.position.hasContentDimensions &&
          list.position.maxScrollExtent > list.position.minScrollExtent
      ? list.position
      : null;

  static ScrollPosition? _listAround(BuildContext focused) {
    final list = Scrollable.maybeOf(focused, axis: Axis.vertical);
    return list == null ? null : _scrolling(list);
  }

  /// La plus haute des listes de la page.
  static ScrollPosition? _mainList(BuildContext page) {
    ScrollPosition? main;
    void visit(Element element) {
      // Un champ de plusieurs lignes défile aussi.
      if (element.widget is EditableText) return;
      if (element case StatefulElement(state: final ScrollableState list)) {
        final position = _scrolling(list);
        if (position != null &&
            position.viewportDimension > (main?.viewportDimension ?? 0)) {
          main = position;
        }
      }
      element.visitChildren(visit);
    }

    page.visitChildElements(visit);
    return main;
  }

  @override
  Widget build(BuildContext context) => FocusRing(
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: child,
    ),
  );
}
