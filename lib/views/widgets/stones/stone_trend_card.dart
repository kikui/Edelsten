import 'package:edelsten/core/close_stones.dart';
import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/new_stones.dart';
import 'package:edelsten/core/stone_ranking.dart';
import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:edelsten/views/widgets/common/trend_bar.dart';
import 'package:edelsten/views/widgets/stones/stone_image.dart';
import 'package:material_ui/material_ui.dart';

/// Une pierre et ce que la communauté y ressent pour un mot ; ouvre sa fiche.
class StoneTrendCard extends StatelessWidget {
  const StoneTrendCard({super.key, required this.trend, required this.onTap});

  final StoneTrend trend;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _StoneCard(
    stone: trend.stone,
    onTap: onTap,
    child: TrendBar(trend: trend.trend, total: trend.people),
  );
}

/// Une pierre et combien de personnes ont cité un chakra pour elle ; ouvre sa
/// fiche.
class StoneChakraCard extends StatelessWidget {
  const StoneChakraCard({super.key, required this.result, required this.onTap});

  final StoneChakra result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final people = result.trend.people;
    return _StoneCard(
      stone: result.stone,
      onTap: onTap,
      child: Text(
        'Cité par $people ${people > 1 ? 'personnes' : 'personne'}',
        style: const TextStyle(color: Palette.soft, fontSize: 13),
      ),
    );
  }
}

/// Une pierre au ressenti proche, avec ce qu'elle a en commun ; ouvre sa fiche.
class CloseStoneCard extends StatelessWidget {
  const CloseStoneCard({super.key, required this.close, required this.onTap});

  final CloseStone close;
  final VoidCallback onTap;

  static const int _shownWords = 3;

  @override
  Widget build(BuildContext context) => _StoneCard(
    stone: close.stone,
    onTap: onTap,
    child: Text(
      'En commun : '
      '${close.words.take(_shownWords).map((word) => word.label).join(', ')}',
      style: const TextStyle(color: Palette.soft, fontSize: 13),
    ),
  );
}

/// Une pierre entrée récemment au catalogue, et si je l'avais demandée ; ouvre
/// sa fiche.
class NewStoneCard extends StatelessWidget {
  const NewStoneCard({super.key, required this.newStone, required this.onTap});

  final NewStone newStone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (:stone, :asked) = newStone;
    return _StoneCard(
      stone: stone,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            stone.overview,
            style: const TextStyle(color: Palette.soft, fontSize: 13),
          ),
          if (asked)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Tu l’avais demandée',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.secondary,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// La photo et le nom d'une pierre, et [child] dessous.
class _StoneCard extends StatelessWidget {
  const _StoneCard({
    required this.stone,
    required this.onTap,
    required this.child,
  });

  final Stone stone;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFF10213B),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        // Lue d'un bloc : la pierre, puis ce qu'on y ressent.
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
                        // Plus grand, il faudrait des miniatures plus
                        // grandes : 3 pixels par point (tool/vignettes.sh).
                        dimension: 64,
                        child: StoneImage(stone.miniature),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            stone.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(height: 4),
                          child,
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
