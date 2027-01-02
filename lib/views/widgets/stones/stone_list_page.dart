import 'package:edelsten/core/models/stone_filters.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:edelsten/views/widgets/stones/stone_filters_sheet.dart';
import 'package:edelsten/views/widgets/stones/stone_search_bar.dart';
import 'package:material_ui/material_ui.dart';

/// Recherche et filtres en haut, puis les pierres, ou ce qui explique leur absence.
class StoneListPage<T extends StoneListModel> extends StatelessWidget {
  const StoneListPage({
    super.key,
    required this.builder,
    required this.title,
    required this.emptyMessage,
    this.filters,
    this.onNotFound,
  });

  final Widget Function(T model) builder;

  /// Pour un lecteur d'écran seulement : l'onglet choisi le montre déjà.
  final String title;
  final String emptyMessage;

  /// Déjà choisis à l'ouverture, d'une page à elle : avec une flèche de retour.
  final StoneFilters? filters;

  /// Demander une pierre dont le nom ne donne rien ; null : rien à proposer.
  final void Function(BuildContext context, String name)? onNotFound;

  @override
  Widget build(BuildContext context) {
    return BaseView<T>(
      onModelReady: (model) {
        if (filters case final filters?) model.filters.addAll(filters);
        model.loadStones();
      },
      onReturn: (model) => model.refresh(),
      builder: (context, model, child) => Scaffold(
        body: GradientBackground(
          child: Column(
            children: [
              Semantics(
                container: true,
                header: true,
                label: title,
                child: const SizedBox(width: double.infinity, height: 1),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isWideScreen(context)
                      ? readableWidth
                      : double.infinity,
                ),
                child: filters == null
                    ? StoneSearchBar(model: model)
                    : SafeArea(
                        bottom: false,
                        child: Row(
                          children: [
                            const SizedBox(width: 10),
                            const BackArrow(),
                            Expanded(child: StoneSearchBar(model: model)),
                          ],
                        ),
                      ),
              ),
              ActiveFilters(model: model),
              Expanded(child: _content(context, model)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, T model) {
    if (model.state == ViewState.busy) {
      return const Loading();
    }
    final message =
        model.errorMessage ??
        (model.stones.isEmpty
            ? emptyMessage
            : model.visibleStones.isEmpty
            ? (model.filters.count == 0
                  ? 'Aucune pierre à ce nom.'
                  : 'Aucune pierre ne correspond.')
            : null);
    if (message == null) {
      return Column(
        children: [
          if (model.approximate) _approximate(context, model),
          Expanded(
            // Un autre ordre se lit depuis le haut.
            child: KeyedSubtree(
              key: ValueKey(model.order),
              child: builder(model),
            ),
          ),
        ],
      );
    }
    final onNotFound = this.onNotFound;
    final name = model.filter.text.trim();
    // Des filtres actifs peuvent la cacher : elle n'est peut-être pas absente.
    final missing =
        onNotFound != null &&
        model.stones.isNotEmpty &&
        name.isNotEmpty &&
        model.filters.count == 0;
    if (!missing) return Center(child: MessageText(message));
    return Center(
      // Le clavier du téléphone laisse peu de place.
      child: SingleChildScrollView(
        child: Column(
          children: [
            MessageText(message),
            _askButton(context, name, const EdgeInsets.all(14)),
          ],
        ),
      ),
    );
  }

  Widget _askButton(BuildContext context, String name, EdgeInsets padding) =>
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: Colors.white54),
          padding: padding,
        ),
        icon: const Icon(Icons.playlist_add),
        label: const Text('Demander cette pierre'),
        onPressed: () => onNotFound!(context, name),
      );

  /// Au-dessus des noms proches : ce n'est peut-être pas une faute de frappe,
  /// mais une pierre absente.
  Widget _approximate(BuildContext context, T model) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
    child: Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        Semantics(
          container: true,
          liveRegion: true,
          child: const Text(
            'Aucune pierre à ce nom. Noms proches :',
            style: TextStyle(color: Colors.white),
          ),
        ),
        if (onNotFound != null && model.filters.count == 0)
          _askButton(
            context,
            model.filter.text.trim(),
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
      ],
    ),
  );
}
