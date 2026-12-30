import 'package:edelsten/core/models/stone_trends.dart';
import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:material_ui/material_ui.dart';

/// « Calme, 12 personnes sur 20 », avec la part en barre.
class TrendBar extends StatelessWidget {
  const TrendBar({
    super.key,
    required this.trend,
    required this.total,
    this.twoLines = false,
  });

  final WordTrend trend;

  /// Toutes les personnes qui ont donné leur avis sur la pierre.
  final int total;

  /// Le compte toujours sous le mot : deux colonnes voisines restent alignées.
  final bool twoLines;

  @override
  Widget build(BuildContext context) {
    final word = Text(
      trend.word.label,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
    );
    final count = Text(
      '${trend.people} ${trend.people > 1 ? 'personnes' : 'personne'} '
      'sur $total',
      style: const TextStyle(color: Palette.soft, fontSize: 13),
    );
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (twoLines) ...[
            word,
            count,
          ] else
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 8,
              children: [word, count],
            ),
          const SizedBox(height: 4),
          // Le texte dit déjà la même chose.
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: trend.people / total,
              minHeight: 5,
              borderRadius: BorderRadius.circular(3),
              color: const Color(0xFFB8C8E3),
              backgroundColor: Colors.white24,
            ),
          ),
        ],
      ),
    );
  }
}
