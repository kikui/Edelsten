import 'package:edelsten/views/widgets/common/focus_ring.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  int times = 1,
}) async {
  for (var i = 0; i < times; i++) {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }
}

/// Ce qui est entouré à l'écran, ou null.
Rect? ring(WidgetTester tester) =>
    tester.state<FocusRingState>(find.byType(FocusRing)).area;

/// L'élément choisi est-il [finder], dedans, ou juste autour (un onglet) ?
bool isChosen(Finder finder) {
  final chosen = FocusManager.instance.primaryFocus?.context;
  if (chosen == null || chosen.widget is FocusScope) return false;
  final wanted = finder.evaluate().toSet();
  var found = wanted.contains(chosen);
  for (final element in wanted) {
    element.visitAncestorElements((ancestor) {
      found |= ancestor == chosen;
      return !found;
    });
  }
  chosen.visitAncestorElements((ancestor) {
    found |= wanted.contains(ancestor);
    return !found;
  });
  return found;
}

/// Tab jusqu'à [finder].
Future<void> tabTo(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 80; i++) {
    if (isChosen(finder)) return;
    await press(tester, LogicalKeyboardKey.tab);
  }
  fail('jamais choisi avec Tab : $finder');
}

/// Fait le tour de l'écran avec Tab : chaque élément choisi doit être entouré et
/// pas caché, et aucun ne doit être sauté.
Future<List<String>> tabProblems(
  WidgetTester tester, {
  ScrollPosition? list,
}) async {
  final problems = <String>{};
  final visited = <FocusNode>{};
  final known = <FocusNode, String>{};
  // Une liste jette ce qui s'éloigne et le reconstruit au retour, avec un autre
  // nœud : même nom au même endroit, c'est le même élément.
  final places = <FocusNode, (String, Offset)>{};
  var furthest = 0.0;

  void look() {
    for (final node in FocusManager.instance.rootScope.traversalDescendants) {
      final context = node.context;
      if (node is FocusScopeNode || context == null || !context.mounted) {
        continue;
      }
      if (ModalRoute.of(context)?.isCurrent ?? true) {
        final name = known[node] = _name(context);
        if (_placeOf(context, list) case final place?) {
          places.putIfAbsent(node, () => (name, place));
        }
      }
    }
  }

  look();
  for (var step = 0; step < 300; step++) {
    await press(tester, LogicalKeyboardKey.tab);
    look();
    final node = FocusManager.instance.primaryFocus!;
    if (!visited.add(node)) break;
    if (list != null && list.pixels > furthest) furthest = list.pixels;
    final name = _name(node.context!);
    final area = ring(tester);
    if (area == null) {
      problems.add('choisi mais pas entouré : $name');
    } else if (area.shortestSide < 16) {
      problems.add('choisi mais presque caché : $name, $area');
    } else if (!_isText(node.context!) &&
        !tester
            .hitTestOnBinding(area.center)
            .path
            .any((hit) => hit.target == node.context!.findRenderObject())) {
      problems.add('choisi mais recouvert : $name, $area');
    }
  }
  // Une liste ne construit que le bout qu'elle montre : Tab peut en sortir trop
  // tôt, s'il n'y a que du texte sur une grande hauteur.
  if (list != null) {
    list.jumpTo(furthest.clamp(0, list.maxScrollExtent));
    while (list.pixels < list.maxScrollExtent) {
      list.jumpTo(
        (list.pixels + list.viewportDimension * 0.5).clamp(
          0,
          list.maxScrollExtent,
        ),
      );
      await tester.pumpAndSettle();
      look();
    }
  }
  final seen = {for (final node in visited) ?places[node]};
  known.removeWhere(
    (node, _) => visited.contains(node) || seen.contains(places[node]),
  );
  problems.addAll(known.values.toSet().map((name) => 'jamais choisi : $name'));
  if (visited.isEmpty) problems.add('rien à choisir');
  return problems.toList();
}

/// Où se trouve un élément, compté depuis le haut de [list] s'il y est ; null
/// s'il n'est pas disposé.
Offset? _placeOf(BuildContext context, ScrollPosition? list) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  final place = box.localToGlobal(Offset.zero);
  final scrolled = list != null && Scrollable.maybeOf(context)?.position == list
      ? list.pixels
      : 0;
  return Offset(
    place.dx.roundToDouble(),
    (place.dy + scrolled).roundToDouble(),
  );
}

bool _isText(BuildContext context) =>
    context.findAncestorWidgetOfExactType<EditableText>() != null;

/// De quoi retrouver l'élément : son premier texte ou son info-bulle.
String _name(BuildContext context) {
  String? found;
  void visit(Element element) {
    final widget = element.widget;
    found ??= switch (widget) {
      final RichText text => text.text.toPlainText(),
      _ => null,
    };
    if (found == null) element.visitChildren(visit);
  }

  if (context.mounted) context.visitChildElements(visit);
  final tooltip = context.findAncestorWidgetOfExactType<Tooltip>()?.message;
  return '${tooltip ?? ''} « ${found ?? context.widget.runtimeType} »';
}
