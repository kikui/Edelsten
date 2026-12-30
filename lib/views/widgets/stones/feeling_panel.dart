import 'package:edelsten/core/french_date.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/views/widgets/common/community_panel.dart';
import 'package:material_ui/material_ui.dart';

/// Un ressenti à lire, avec [actions] en dessous.
class FeelingPanel extends StatelessWidget {
  const FeelingPanel({super.key, required this.feeling, required this.actions});

  final Feeling feeling;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    return CommunityPanel(
      mine: feeling.mine,
      children: [
        Text(
          feeling.gone
              ? 'Ce ressenti ne se montre plus : supprimé ou signalé.'
              : '${feeling.author}${feeling.mine ? ' (toi)' : ''}, '
                    'le ${frenchDate(feeling.date)}',
          style: CommunityPanel.small,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final word in feeling.words) _word(word.label)],
        ),
        if (feeling.chakras.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '${feeling.chakras.length > 1 ? 'Chakras' : 'Chakra'} : '
            '${feeling.chakras.map((chakra) => chakra.label).join(', ')}',
            style: CommunityPanel.small,
          ),
        ],
        if (feeling.text.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(feeling.text, style: const TextStyle(color: Colors.white)),
        ],
        if (feeling.hidden) ...[
          const SizedBox(height: 8),
          const Text(
            'Masqué après ${Feeling.maxReports} signalements : personne '
            'd’autre ne le voit. Tu peux le supprimer et en écrire un autre.',
            style: CommunityPanel.small,
          ),
        ],
        const SizedBox(height: 4),
        actions,
      ],
    );
  }

  Widget _word(String label) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF182132),
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
      ),
    ),
  );
}

/// Sous un ressenti que j'ai écrit : combien s'y retrouvent, et le supprimer.
class MyFeelingActions extends StatelessWidget {
  const MyFeelingActions({
    super.key,
    required this.feeling,
    required this.onDelete,
  });

  final Feeling feeling;

  /// Null : pas maintenant.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(switch (feeling.votes) {
          0 => 'Pas encore de « pareil pour moi »',
          1 => 'Pareil pour 1 personne',
          final votes => 'Pareil pour $votes personnes',
        }, style: CommunityPanel.small),
      ),
      IconButton(
        tooltip: 'Supprimer mon ressenti',
        color: Colors.white,
        icon: const Icon(Icons.delete_outline),
        onPressed: onDelete,
      ),
    ],
  );
}
