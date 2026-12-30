import 'dart:math';

import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:material_ui/material_ui.dart';

/// Le nom et le résumé d'une pierre, au bas de sa photo, sur un voile qui les
/// garde lisibles même si elle est blanche. S'il manque de la place, un résumé
/// agrandi reprend sa taille d'origine, puis perd des lignes, puis le nom
/// rétrécit : rien ne déborde. À côté de la photo, le voile ne sert pas ([veiled]).
class PhotoCaption extends StatelessWidget {
  const PhotoCaption({
    super.key,
    required this.title,
    required this.overview,
    required this.titleSize,
    this.overviewSize,
    this.overviewLines = 2,
    this.centered = false,
    this.padding = const EdgeInsets.fromLTRB(20, _fade, 20, 20),
    this.veiled = true,
  });

  final String title;
  final String overview;
  final double titleSize;
  final double? overviewSize;
  final int overviewLines;
  final bool centered;

  /// En haut, au moins [_fade] : le voile n'y est pas encore entier.
  final EdgeInsets padding;

  final bool veiled;

  static const double _fade = 32;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: veiled ? const _Veil() : null,
    child: Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, space) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: centered
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: space.maxHeight),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: titleSize,
                  ),
                ),
              ),
            ),
            Flexible(
              child: _WholeLines(
                overview,
                maxLines: overviewLines,
                textAlign: centered ? TextAlign.center : TextAlign.start,
                style: TextStyle(color: Colors.white, fontSize: overviewSize),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Un texte qui ne montre que des lignes entières, dans la hauteur donnée.
class _WholeLines extends StatelessWidget {
  const _WholeLines(
    this.text, {
    required this.maxLines,
    required this.textAlign,
    required this.style,
  });

  final String text;
  final int maxLines;
  final TextAlign textAlign;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
      );
      var scaler = MediaQuery.textScalerOf(context);
      var fitting = 0;
      for (final largest in [double.infinity, 1.6, 1.3, 1.0]) {
        scaler = largest.isFinite
            ? scaler.clamp(maxScaleFactor: largest)
            : scaler;
        painter
          ..textScaler = scaler
          ..maxLines = null;
        fitting = min(maxLines, space.maxHeight ~/ painter.preferredLineHeight);
        if (fitting == 0) continue;
        painter
          ..maxLines = fitting
          ..layout(maxWidth: space.maxWidth);
        if (!painter.didExceedMaxLines) break;
      }
      painter.dispose();
      // Un lecteur d'écran le lit quand même.
      if (fitting == 0) return Semantics(label: text);
      return Text(
        text,
        textAlign: textAlign,
        maxLines: fitting,
        textScaler: scaler,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    },
  );
}

class _Veil extends CustomPainter {
  const _Veil();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Palette.veil.withValues(alpha: 0),
            Palette.veil,
            Palette.veil,
          ],
          stops: [0, min(1, PhotoCaption._fade / size.height), 1],
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(_Veil oldDelegate) => false;
}
