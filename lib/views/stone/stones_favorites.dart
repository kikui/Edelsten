import 'package:edelsten/core/viewmodels/favorites_model.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

class StonesFavoritesView extends StatelessWidget {
  const StonesFavoritesView({super.key});

  @override
  Widget build(BuildContext context) {
    return StoneListPage<FavoritesModel>(
      title: 'Favoris',
      emptyMessage: 'Aucune pierre en favori.',
      builder: (model) => StonesGridViewWidget(
        stones: model.visibleStones,
        model: model,
        // Pendant une recherche ou un filtre, la place va aux pierres.
        header: model.canRecur && !model.searching && model.filters.count == 0
            ? FavoritesSummary(model: model)
            : null,
      ),
    );
  }
}
