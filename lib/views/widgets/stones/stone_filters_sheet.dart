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

class StoneFiltersSheet extends StatelessWidget {
  const StoneFiltersSheet({super.key, required this.model});

  final StoneListModel model;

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

  Widget _section<T>(
    String title,
    List<T> values,
    Set<T> selected,
    String Function(T) label, {
    Widget Function(T)? avatar,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Heading(title, style: Heading.light),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in values)
                FilterChip(
                  avatar: avatar?.call(value),
                  label: Text(label(value)),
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
