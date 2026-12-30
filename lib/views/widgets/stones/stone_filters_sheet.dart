import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/stone_order.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/widgets/common/failure_text.dart';
import 'package:edelsten/views/widgets/common/heading.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Ouvre le choix de l'ordre et des filtres. La liste derrière suit chaque appui.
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

  /// Pourquoi le dernier ordre demandé n'a pas pu l'être.
  String? _orderFailure;

  Future<void> _sortBy(StoneOrder order) async {
    // Encore là si on referme les filtres avant la réponse.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _orderFailure = null);
    if (await model.sortBy(order)) return;
    final failure = failureText(
      'Tri par ressentis impossible',
      isSample: model.isSample,
    );
    if (mounted) {
      setState(() => _orderFailure = failure);
    } else if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(failure)));
    }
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
                  _orderSection(),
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
                child: const Text('Effacer les filtres'),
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

  Widget _orderSection() {
    final wanted = model.pendingOrder ?? model.order;
    final note = model.pendingOrder != null
        ? 'Lecture des ressentis…'
        : _orderFailure ??
              (model.order == StoneOrder.people && model.isSample
                  ? 'Communauté d’exemple : ressentis inventés.'
                  : null);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Heading('Trier', style: Heading.light),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final order in StoneOrder.values)
                ChoiceChip(
                  label: Text(order.label, softWrap: true, maxLines: 4),
                  selected: order == wanted,
                  onSelected: (_) => _sortBy(order),
                ),
            ],
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Text(note),
              ),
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

/// L'ordre et les filtres choisis, sous la recherche : un appui les retire.
class ActiveFilters extends StatelessWidget {
  const ActiveFilters({super.key, required this.model});

  final StoneListModel model;

  @override
  Widget build(BuildContext context) {
    final filters = model.filters;
    final sorted = model.order != StoneOrder.name;
    if (filters.count == 0 && !sorted) return const SizedBox.shrink();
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
          if (sorted)
            _removable(
              'Tri : ${model.order.label.toLowerCase()}',
              () => model.sortBy(StoneOrder.name),
              tooltip: 'Revenir au tri par nom',
            ),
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

  Widget _chip<T>(String label, Set<T> selected, T value) =>
      _removable(label, () => model.toggleFilter(selected, value));

  Widget _removable(
    String label,
    VoidCallback remove, {
    String tooltip = 'Retirer ce filtre',
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InputChip(
        label: Text(label),
        deleteButtonTooltipMessage: tooltip,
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
