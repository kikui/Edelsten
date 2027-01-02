import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:material_ui/material_ui.dart';

class TitleAndDescription extends StatelessWidget {
  const TitleAndDescription({
    super.key,
    required this.title,
    required this.content,
    this.mark = '',
    this.contentStyle,
  });

  final String title;
  final String content;

  /// Renvoi vers les sources, après le titre.
  final String mark;

  /// En plus du style ordinaire : souligné, s'il s'ouvre.
  final TextStyle? contentStyle;

  @override
  Widget build(BuildContext context) {
    // Lus d'un bloc : « Dureté, 7 ».
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty)
            Text.rich(
              TextSpan(
                text: title,
                children: [if (mark.isNotEmpty) sourceMark(mark)],
              ),
              style: TextStyle(
                color: Theme.of(context).colorScheme.secondary,
                fontSize: 15,
              ),
            ),
          // Vide sous un titre : rien de livré, la communauté dit la suite.
          if (content.isNotEmpty || title.isEmpty)
            Text(
              content,
              style: const TextStyle(color: Colors.white).merge(contentStyle),
            ),
        ],
      ),
    );
  }
}

/// Le renvoi « [1] » vers l'onglet Sources, discret.
TextSpan sourceMark(String mark) => TextSpan(
  text: ' $mark',
  style: const TextStyle(color: Palette.soft, fontSize: 11),
);
