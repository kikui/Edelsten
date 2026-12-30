import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/stones/stone_filters_sheet.dart';
import 'package:material_ui/material_ui.dart';

/// Barre de recherche : un appui l'ouvre, la croix l'efface et la referme. Le
/// bouton de droite ouvre l'ordre et les filtres.
class StoneSearchBar extends StatelessWidget {
  const StoneSearchBar({super.key, required this.model});

  final StoneListModel model;

  @override
  Widget build(BuildContext context) {
    final filterCount = model.filters.count;
    return Actions(
      // Échap referme la recherche, d'où qu'on soit dans la barre. Les
      // propositions, si elles sont ouvertes, prennent le premier.
      actions: {
        if (model.searching)
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) => model.toggleSearch(),
          ),
      },
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: Row(
              children: [
                IconButton(
                  tooltip: model.searching
                      ? 'Fermer la recherche'
                      : 'Rechercher',
                  icon: Icon(model.searching ? Icons.close : Icons.search),
                  onPressed: model.toggleSearch,
                ),
                Expanded(
                  child: model.searching
                      ? _field(context)
                      : InkWell(
                          onTap: model.toggleSearch,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 14),
                            child: Text('Chercher une pierre'),
                          ),
                        ),
                ),
                IconButton(
                  tooltip: 'Trier et filtrer',
                  icon: Badge.count(
                    count: filterCount,
                    isLabelVisible: filterCount > 0,
                    child: const Icon(Icons.tune),
                  ),
                  onPressed: model.stones.isEmpty
                      ? null
                      : () {
                          model.searchFocus.unfocus();
                          showStoneFilters(context, model);
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Le clavier du téléphone se ferme : la pierre choisie est visible dans la
  /// liste. Sur un ordinateur, Tab repart de la barre, pas du haut de la page.
  void _leaveField() => model.searchFocus.unfocus(
    disposition: UnfocusDisposition.previouslyFocusedChild,
  );

  Widget _field(BuildContext context) => Theme(
    // La proposition choisie avec les flèches : 3 pour 1 sur les autres.
    data: Theme.of(context).copyWith(focusColor: const Color(0xFF7F95BA)),
    child: _autocomplete(),
  );

  Widget _autocomplete() {
    return Autocomplete<Stone>(
      textEditingController: model.filter,
      focusNode: model.searchFocus,
      displayStringForOption: (stone) => stone.title,
      optionsBuilder: (value) => model.suggestions(value.text),
      onSelected: (_) => _leaveField(),
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
          TextField(
            controller: controller,
            focusNode: focusNode,
            autocorrect: false,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Nom de la pierre...',
              hintMaxLines: 2,
              border: InputBorder.none,
            ),
            // Dans un navigateur, l'infobulle du bouton, restée sous la souris,
            // change de place dans la page quand les propositions se ferment :
            // le champ ne serait plus choisi, et la suite du nom se perdrait.
            onChanged: (_) => Tooltip.dismissAllToolTips(),
            // Pas la sortie habituelle : elle oublierait d'où l'on vient.
            onEditingComplete: controller.clearComposing,
            onSubmitted: (_) {
              onSubmitted();
              _leaveField();
            },
            onTapOutside: (_) => focusNode.unfocus(),
          ),
    );
  }
}
