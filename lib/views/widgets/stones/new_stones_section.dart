import 'package:edelsten/core/new_stones.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:edelsten/views/widgets/stones/stone_trend_card.dart';
import 'package:material_ui/material_ui.dart';

/// Sur l'accueil : les pierres entrées récemment au catalogue, celles que
/// j'avais demandées en tête. Rien s'il n'y en a pas.
class NewStonesSection extends StatelessWidget {
  const NewStonesSection({super.key, required this.stones});

  final List<NewStone> stones;

  @override
  Widget build(BuildContext context) {
    if (stones.isEmpty) return const SizedBox.shrink();
    final asked = stones.where((stone) => stone.asked).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        const Heading('Nouvelles dans le grimoire'),
        const SizedBox(height: 10),
        FirstItems(
          // Aucune de celles que j'attendais ne se cache derrière le bouton.
          shown: asked > 3 ? asked : 3,
          more: (others) => others == 1
              ? 'Voir l’autre nouvelle pierre'
              : 'Voir $others autres nouvelles pierres',
          children: [
            for (final stone in stones)
              NewStoneCard(
                key: ValueKey(stone.stone.id),
                newStone: stone,
                onTap: () => Navigator.pushNamed(
                  context,
                  RoutesNames.stone(stone.stone.id),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
