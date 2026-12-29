import 'package:edelsten/core/stone_ranking.dart';
import 'package:edelsten/views/widgets/common/trend_bar.dart';
import 'package:edelsten/views/widgets/stones/stone_image.dart';
import 'package:material_ui/material_ui.dart';

/// Une pierre et ce que la communauté y ressent pour un mot ; ouvre sa fiche.
class StoneTrendCard extends StatelessWidget {
  const StoneTrendCard({super.key, required this.trend, required this.onTap});

  final StoneTrend trend;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFF10213B),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        // Lue d'un bloc : la pierre, son mot, combien de personnes.
        child: MergeSemantics(
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox.square(
                        dimension: 64,
                        child: StoneImage(trend.stone.defaultPicture),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            trend.stone.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(height: 4),
                          TrendBar(trend: trend.trend, total: trend.people),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
