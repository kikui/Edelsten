import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/common/heading.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Ouvre le choix des filtres. La liste derrière suit chaque appui.
Future<void> showStoneFilters(BuildContext context, StoneListModel model) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ListenableBuilder(
      listenable: model,
      builder: (context, _) => StoneFiltersSheet(model: model),
    ),
  );
}

class StoneFiltersSheet extends StatefulWidget {
  const StoneFiltersSheet({super.key, required this.model});

  /// Les pays montrés d'emblée ; il y en a plus de 80 dans le catalogue.
  static const shownCountries = 12;

  final StoneListModel model;

  @override
  State<StoneFiltersSheet> createState() => _StoneFiltersSheetState();
}

class _StoneFiltersSheetState extends State<StoneFiltersSheet> {
  StoneListModel get model => widget.model;

  late final List<String> _countries = model.availableCountries;
  late List<String> _mainCountries = _shortList();
  bool _allCountries = false;

  /// Les plus fréquents, et ceux déjà choisis : aucun filtre ne se cache. Fixée
  /// d'avance, pour qu'un pays retiré ne disparaisse pas sous le doigt.
  List<String> _shortList() {
    final main = model.mainCountries(StoneFiltersSheet.shownCountries);
    return [
      for (final country in _countries)
        if (main.contains(country) || model.filters.countries.contains(country))
          country,
    ];
  }

  void _toggleCountries() => setState(() {
    _allCountries = !_allCountries;
    _mainCountries = _shortList();
  });

  @override
  Widget build(BuildContext context) {
    final filters = model.filters;
    final count = model.visibleStones.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _section(
                    'Couleur',
                    model.availableColors,
                    filters.colors,
                    (color) => color.label,
                    avatar: (color) => ColorDot(color),
                  ),
                  _section(
                    'Dureté (échelle de Mohs)',
                    model.availableHardness,
                    filters.hardness,
                    (level) => level.label,
                  ),
                  _section(
                    'Famille',
                    model.availableFamilies,
                    filters.families,
                    (family) => family,
                  ),
                  _section(
                    'Provenance',
                    _allCountries ? _countries : _mainCountries,
                    filters.countries,
                    (country) => country,
                    action: _countries.length > StoneFiltersSheet.shownCountries
                        ? _countriesButton()
                        : null,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // L'un sous l'autre si le texte est grand.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              TextButton(
                onPressed: filters.count == 0 ? null : model.clearFilters,
                child: const Text('Tout effacer'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(switch (count) {
                  0 => 'Aucune pierre',
                  1 => 'Voir 1 pierre',
                  _ => 'Voir $count pierres',
                }),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Avant les pays : au clavier, ceux qu'il ajoute viennent juste après.
  Widget _countriesButton() => TextButton(
    onPressed: _toggleCountries,
    child: Text(
      _allCountries ? 'Moins de pays' : 'Voir les ${_countries.length} pays',
    ),
  );

  Widget _section<T>(
    String title,
    List<T> values,
    Set<T> selected,
    String Function(T) label, {
    Widget Function(T)? avatar,
    Widget? action,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              Heading(title, style: Heading.light),
              ?action,
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in values)
                FilterChip(
                  avatar: avatar?.call(value),
                  // En grand texte, un long nom passe à la ligne au lieu d'être
                  // coupé.
                  label: Text(label(value), softWrap: true, maxLines: 4),
                  selected: selected.contains(value),
                  onSelected: (_) => model.toggleFilter(selected, value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Les filtres choisis, sous la recherche : un appui retire le filtre.
class ActiveFilters extends StatelessWidget {
  const ActiveFilters({super.key, required this.model});

  final StoneListModel model;

  @override
  Widget build(BuildContext context) {
    final filters = model.filters;
    if (filters.count == 0) return const SizedBox.shrink();
    return SizedBox(
      height: 58,
      child: ListView(
        scrollDirection: Axis.horizontal,
        // Sous la barre de recherche, au milieu sur un écran large.
        padding: readablePadding(
          context,
          const EdgeInsets.fromLTRB(20, 0, 12, 10),
        ),
        children: [
          for (final color in filters.colors)
            _chip(color.label, filters.colors, color),
          for (final level in filters.hardness)
            _chip('Dureté : ${level.label}', filters.hardness, level),
          for (final family in filters.families)
            _chip(family, filters.families, family),
          for (final country in filters.countries)
            _chip(country, filters.countries, country),
        ],
      ),
    );
  }

  Widget _chip<T>(String label, Set<T> selected, T value) {
    void remove() => model.toggleFilter(selected, value);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InputChip(
        label: Text(label),
        deleteButtonTooltipMessage: 'Retirer ce filtre',
        onDeleted: remove,
        onPressed: remove,
      ),
    );
  }
}

class ColorDot extends StatelessWidget {
  const ColorDot(this.color, {super.key});

  final StoneColor color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color(color.argb),
        border: Border.all(color: Colors.black38),
      ),
      child: const SizedBox.square(dimension: 18),
    );
  }
}
