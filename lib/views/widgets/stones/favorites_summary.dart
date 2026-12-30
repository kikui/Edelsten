import 'package:edelsten/core/viewmodels/favorites_model.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:material_ui/material_ui.dart';

/// Les ressentis et les chakras qui reviennent d'un favori à l'autre.
class FavoritesSummary extends StatelessWidget {
  const FavoritesSummary({super.key, required this.model});

  final FavoritesModel model;

  @override
  Widget build(BuildContext context) {
    final recurring = model.recurring;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        margin: const EdgeInsets.only(top: 8, bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white12,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Heading('Ce qui revient dans tes favoris'),
            const SizedBox(height: 8),
            if (recurring == null && model.recurringFailed)
              RetryMessage(
                'Ressentis indisponibles.',
                online: !model.isSample,
                // La liste, elle, est là : inutile de le rappeler.
                reassuring: false,
                onRetry: model.loadRecurring,
              )
            else if (recurring == null)
              const Loading()
            else ...[
              if (recurring.isEmpty)
                const Text(
                  'Aucun ressenti ne revient encore d’un favori à l’autre.',
                  style: TextStyle(color: Colors.white),
                ),
              if (recurring.words.isNotEmpty)
                _names([
                  for (final word in recurring.words)
                    (word.name.label, word.stones),
                ]),
              if (recurring.chakras.isNotEmpty) ...[
                if (recurring.words.isNotEmpty) const SizedBox(height: 10),
                const Heading('Chakras'),
                const SizedBox(height: 6),
                _names([
                  for (final chakra in recurring.chakras)
                    (chakra.name.label, chakra.stones),
                ]),
              ],
              const SizedBox(height: 10),
              CommunityNotice(isSample: model.isSample),
            ],
          ],
        ),
      ),
    );
  }

  /// « Calme · 3 pierres », les uns à la suite des autres.
  Widget _names(List<(String, int)> names) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (name, stones) in names)
        Semantics(
          container: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white38),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '$name · $stones pierres',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
    ],
  );
}
