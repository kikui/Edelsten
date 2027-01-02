import 'dart:math';

import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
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
          // Téléphone couché, clavier ouvert : de quoi voir les propositions.
          padding: model.searching && isLowScreen(context)
              ? const EdgeInsets.symmetric(horizontal: 20, vertical: 4)
              : const EdgeInsets.all(20),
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
    child: _autocomplete(low: isLowScreen(context)),
  );

  Widget _autocomplete({required bool low}) {
    return Autocomplete<Stone>(
      textEditingController: model.filter,
      focusNode: model.searchFocus,
      displayStringForOption: (stone) => stone.title,
      optionsBuilder: (value) => model.suggestions(value.text),
      onSelected: (_) => _leaveField(),
      optionsViewBuilder: (context, choose, stones) => _Suggestions(
        stones: stones.toList(),
        otherNameOf: (stone) => model.otherNameFound(stone),
        sideways: low,
        onChoose: choose,
      ),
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

/// Les propositions, l'une sous l'autre ; [sideways], côte à côte : sur un
/// téléphone couché, le clavier n'en laisserait voir qu'une.
class _Suggestions extends StatelessWidget {
  const _Suggestions({
    required this.stones,
    required this.otherNameOf,
    required this.sideways,
    required this.onChoose,
  });

  final List<Stone> stones;
  final String? Function(Stone stone) otherNameOf;
  final bool sideways;
  final ValueChanged<Stone> onChoose;

  @override
  Widget build(BuildContext context) {
    final highlighted = AutocompleteHighlightedOption.of(context);
    return Material(
      elevation: 4,
      child: ConstrainedBox(
        constraints: sideways
            ? BoxConstraints.tightFor(
                height: max(48, MediaQuery.textScalerOf(context).scale(32)),
              )
            : const BoxConstraints(maxHeight: 200),
        child: ListView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: !sideways,
          scrollDirection: sideways ? Axis.horizontal : Axis.vertical,
          itemCount: stones.length,
          itemBuilder: (context, index) => _Suggestion(
            title: stones[index].title,
            otherName: otherNameOf(stones[index]),
            sideways: sideways,
            highlighted: index == highlighted,
            onTap: () => onChoose(stones[index]),
          ),
        ),
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({
    required this.title,
    required this.otherName,
    required this.sideways,
    required this.highlighted,
    required this.onTap,
  });

  final String title;

  /// Celui qui l'a fait trouver, sans quoi la proposition surprendrait.
  final String? otherName;
  final bool sideways;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (highlighted) {
      // Choisie avec les flèches : la garder à l'écran.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Scrollable.ensureVisible(context, alignment: 0.5);
      });
    }
    final text = Text(otherName == null ? title : '$title ($otherName)');
    return Semantics(
      button: true,
      selected: highlighted,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          color: highlighted ? Theme.of(context).focusColor : null,
          padding: sideways
              ? const EdgeInsets.symmetric(horizontal: 16)
              : const EdgeInsets.all(16),
          child: sideways ? Center(child: text) : text,
        ),
      ),
    );
  }
}
