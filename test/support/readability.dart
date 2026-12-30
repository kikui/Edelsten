import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Donne une photo toute blanche à chaque pierre : le pire fond pour un texte
/// blanc posé dessus.
class WhitePhotos extends CachingAssetBundle {
  static final Uint8List _white = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4//8/AAX+Av4N70a4'
    'AAAAAElFTkSuQmCC',
  );

  @override
  Future<ByteData> load(String key) async =>
      key.startsWith('assets/images/stones/') ||
          key.startsWith('assets/images/thumbnails/')
      ? ByteData.sublistView(_white)
      : rootBundle.load(key);
}

/// La vraie police d'Android : celle des tests, bien plus large, couperait des
/// textes qui tiennent sur un téléphone.
Future<void> loadRoboto() async {
  final fonts =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$fonts/$name').readAsBytes());
  await (FontLoader('Roboto')
        ..addFont(read('Roboto-Regular.ttf'))
        ..addFont(read('Roboto-Medium.ttf'))
        ..addFont(read('Roboto-Bold.ttf')))
      .load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(read('MaterialIcons-Regular.otf'))).load();
}

/// Contraste entre deux couleurs opaques, de 1 à 21, selon les WCAG.
double contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

/// Les textes et les icônes à l'écran trop peu visibles sur ce qu'il y a
/// derrière eux : 4,5 pour 1 demandé, 3 pour un grand texte ou une icône
/// (WCAG, niveau AA). Ce qui est désactivé n'est pas contrôlé.
///
/// L'écran est dessiné trois fois : textes en noir, en blanc (ce qui change est
/// l'emplacement des lettres visibles), puis invisibles (il reste le fond).
Future<List<String>> contrastProblems(WidgetTester tester) async {
  final paragraphs = {
    for (final element in find.byType(RichText).evaluate())
      if (element.renderObject case final RenderParagraph paragraph
          when !_disabled(element) && _onTop(element))
        paragraph: paragraph.text,
  };
  final black = await _capture(tester, paragraphs.keys, Colors.black);
  final white = await _capture(tester, paragraphs.keys, Colors.white);
  final empty = await _capture(tester, paragraphs.keys, Colors.transparent);
  paragraphs.forEach((paragraph, text) => paragraph.text = text);
  await tester.pump();

  final problems = <String>[];
  final screen = Offset.zero & tester.view.physicalSize;
  final areas = [
    for (final paragraph in paragraphs.keys) _visibleArea(paragraph),
  ];
  for (final (index, text) in paragraphs.values.indexed) {
    final area = areas[index].intersect(screen);
    // Un texte dessiné par-dessus : le nombre sur l'icône des notes.
    final above = areas.skip(index + 1).where(area.overlaps).toList();
    if (area.width < 1 || area.height < 1) continue;
    final behind = <int>{};
    for (var y = area.top.ceil(); y < area.bottom.floor(); y++) {
      for (var x = area.left.ceil(); x < area.right.floor(); x++) {
        final point = Offset(x + 0.5, y + 0.5);
        if (above.any((area) => area.contains(point))) continue;
        final at = (y * screen.width.toInt() + x) * 4;
        // Le cœur des lettres : leur bord est à moitié transparent.
        if (white.getUint8(at) - black.getUint8(at) > 128) {
          behind.add(empty.getUint32(at));
        }
      }
    }
    if (behind.isEmpty) continue;
    for (final (style, words) in _styles(text)) {
      final color = style.color ?? Colors.black;
      final isIcon = style.fontFamily?.contains('MaterialIcons') ?? false;
      final size = style.fontSize ?? 14;
      final isBold = (style.fontWeight ?? FontWeight.w400).value >= 700;
      final needed = isIcon || size >= 24 || (isBold && size >= 18.66)
          ? 3.0
          : 4.5;
      final found = behind
          .map((rgba) => Color((rgba >> 8) | 0xFF000000))
          .map((back) => contrast(Color.alphaBlend(color, back), back))
          .reduce(min);
      if (found < needed) {
        problems.add(
          'contraste ${found.toStringAsFixed(2)} au lieu de $needed : '
          '${isIcon ? 'icône ${words.runes.first.toRadixString(16)}' : '« $words »'}',
        );
      }
    }
  }
  return problems;
}

/// Les textes à l'écran dont la fin manque.
List<String> croppedTexts() => [
  for (final element in find.byType(RichText).evaluate())
    if (element.renderObject case final RenderParagraph paragraph
        when _onTop(element) &&
            (paragraph.didExceedMaxLines ||
                paragraph.textSize.width > paragraph.size.width + 1))
      paragraph.text.toPlainText(),
];

/// Les titres qu'un lecteur d'écran trouve.
List<String> headings(WidgetTester tester) {
  final found = <String>[];
  void visit(SemanticsNode node) {
    if (node.getSemanticsData().flagsCollection.isHeader) {
      found.add(node.getSemanticsData().label);
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

/// Les boutons trop petits pour un doigt, ou sans nom pour un lecteur d'écran.
/// Ceux que le bord d'une liste coupe ne se mesurent pas.
List<String> buttonProblems(WidgetTester tester, {double smallest = 44}) {
  final problems = <String>[];
  void visit(SemanticsNode node, Matrix4 above, List<Rect> lists) {
    final toScreen = above.multiplied(node.transform ?? Matrix4.identity());
    final area = MatrixUtils.transformRect(toScreen, node.rect);
    final data = node.getSemanticsData();
    final scrolls = [
      SemanticsAction.scrollUp,
      SemanticsAction.scrollDown,
      SemanticsAction.scrollLeft,
      SemanticsAction.scrollRight,
    ].any(data.hasAction);
    if (!node.isMergedIntoParent &&
        !data.flagsCollection.isHidden &&
        !data.flagsCollection.isTextField &&
        data.hasAction(SemanticsAction.tap)) {
      final name = '${data.label} ${data.tooltip}'.trim();
      if (name.isEmpty) problems.add('bouton sans nom : $area');
      // Un demi-pixel : les arrondis des mesures.
      final cut = lists.any((list) {
        final inside = list.deflate(0.5);
        return area.top <= inside.top ||
            area.bottom >= inside.bottom ||
            area.left <= inside.left ||
            area.right >= inside.right;
      });
      if (!cut && (area.width < smallest || area.height < smallest)) {
        problems.add('bouton trop petit : « $name », ${area.size}');
      }
    }
    node.visitChildren((child) {
      visit(child, toScreen, [...lists, if (scrolls) area]);
      return true;
    });
  }

  visit(_semanticsRoot(tester), Matrix4.identity(), const []);
  return problems;
}

SemanticsNode _semanticsRoot(WidgetTester tester) =>
    tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!;

/// Pas sous une fenêtre ouverte par-dessus.
bool _onTop(Element element) => ModalRoute.of(element)?.isCurrent ?? true;

/// Ce que les listes et les cadres autour en laissent voir.
Rect _visibleArea(RenderBox box) {
  var area = Offset.zero & box.size;
  RenderObject child = box;
  while (true) {
    final parent = child.parent;
    if (parent == null) return area;
    final clip = parent.describeApproximatePaintClip(child);
    final toParent = Matrix4.identity();
    parent.applyPaintTransform(child, toParent);
    // Le cadre est donné dans les mesures du parent.
    area = MatrixUtils.transformRect(toParent, area);
    if (clip != null) area = area.intersect(clip);
    if (area.isEmpty) return Rect.zero;
    child = parent;
  }
}

bool _disabled(Element element) {
  var disabled = false;
  element.visitAncestorElements((ancestor) {
    disabled = switch (ancestor.widget) {
      final ButtonStyleButton button => !button.enabled,
      final IconButton button => button.onPressed == null,
      final RawChip chip => !chip.isEnabled,
      _ => false,
    };
    return !disabled;
  });
  return disabled;
}

Iterable<(TextStyle, String)> _styles(InlineSpan text) {
  final found = <(TextStyle, String)>[];
  void visit(InlineSpan span, TextStyle above) {
    final style = above.merge(span.style);
    if (span is! TextSpan) return;
    if (span.text?.trim().isNotEmpty ?? false) found.add((style, span.text!));
    for (final child in span.children ?? const <InlineSpan>[]) {
      visit(child, style);
    }
  }

  visit(text, const TextStyle());
  return found;
}

InlineSpan _painted(InlineSpan span, Color color) => span is TextSpan
    ? TextSpan(
        text: span.text,
        style: (span.style ?? const TextStyle()).copyWith(
          color: color,
          decorationColor: color,
        ),
        children: [
          for (final child in span.children ?? const <InlineSpan>[])
            _painted(child, color),
        ],
      )
    : span;

Future<ByteData> _capture(
  WidgetTester tester,
  Iterable<RenderParagraph> paragraphs,
  Color color,
) async {
  for (final paragraph in paragraphs) {
    paragraph.text = _painted(paragraph.text, color);
  }
  await tester.pump();
  final view = tester.binding.renderViews.single;
  return (await tester.runAsync(() async {
    final image = await (view.debugLayer! as OffsetLayer).toImage(
      view.paintBounds,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return bytes!;
  }))!;
}
