import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/stones/stone_filters_sheet.dart';
import 'package:material_ui/material_ui.dart';

/// Barre de recherche : un appui l'ouvre, la croix l'efface et la referme. Le
/// bouton de droite ouvre les filtres.
class StoneSearchBar extends StatelessWidget {
  const StoneSearchBar({super.key, required this.model});

  final StoneListModel model;

  @override
  Widget build(BuildContext context) {
    final filterCount = model.filters.count;
    return SafeArea(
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
                tooltip: model.searching ? 'Fermer la recherche' : 'Rechercher',
                icon: Icon(model.searching ? Icons.close : Icons.search),
                onPressed: model.toggleSearch,
              ),
              Expanded(
                child: model.searching
                    ? _field()
                    : InkWell(
                        onTap: model.toggleSearch,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Text('Chercher une pierre'),
                        ),
                      ),
              ),
              IconButton(
                tooltip: 'Filtrer',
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
    );
  }

  Widget _field() {
    return Autocomplete<Stone>(
      textEditingController: model.filter,
      focusNode: model.searchFocus,
      displayStringForOption: (stone) => stone.title,
      optionsBuilder: (value) => model.suggestions(value.text),
      // Le clavier se ferme : la pierre choisie est visible dans la liste.
      onSelected: (_) => model.searchFocus.unfocus(),
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
          TextField(
            controller: controller,
            focusNode: focusNode,
            autofocus: true,
            autocorrect: false,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Nom de la pierre...',
              hintMaxLines: 2,
              border: InputBorder.none,
            ),
            onSubmitted: (_) => onSubmitted(),
            onTapOutside: (_) => focusNode.unfocus(),
          ),
    );
  }
}
