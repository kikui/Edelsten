import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/viewmodels/corrections_model.dart';
import 'package:edelsten/views/widgets/common/title_content.dart';
import 'package:edelsten/views/widgets/stones/similar_links.dart';
import 'package:edelsten/views/widgets/stones/stone_corrections.dart';
import 'package:material_ui/material_ui.dart';

/// Les données de la fiche, chacune avec ses sources et, dessous, la correction
/// que la communauté a approuvée ; puis toutes les corrections proposées. Un
/// pays, une couleur ou la famille ouvre les pierres qui les ont aussi.
class OverviewStoneWidget extends StatefulWidget {
  const OverviewStoneWidget({
    super.key,
    required this.stone,
    required this.others,
    required this.corrections,
    required this.onOpenSimilar,
  });

  final Stone stone;

  /// Les autres pierres du catalogue : pas de lien vers une liste sans elles.
  final List<Stone> others;
  final CorrectionsModel corrections;
  final void Function(StoneFilters filters) onOpenSimilar;

  @override
  State<OverviewStoneWidget> createState() => _OverviewStoneWidgetState();
}

class _OverviewStoneWidgetState extends State<OverviewStoneWidget> {
  Stone get stone => widget.stone;

  @override
  void initState() {
    super.initState();
    widget.corrections.open(stone);
  }

  @override
  Widget build(BuildContext context) {
    final names = widget.corrections.adoptedNames;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _line(
          Icons.language,
          StoneField.countries,
          hint: 'Voir les pierres du même pays',
          values: [
            for (final country in stone.countries)
              (label: country, filters: StoneFilters(countries: [country])),
          ],
        ),
        const SizedBox(height: 10),
        _line(Icons.brush, StoneField.ethymology),
        const SizedBox(height: 10),
        _line(
          Icons.palette,
          StoneField.colors,
          hint: 'Voir les pierres de la même couleur',
          values: [
            for (final color in stone.colors)
              (label: color.label, filters: StoneFilters(colors: [color])),
          ],
        ),
        const SizedBox(height: 25),
        _pair(_family(), _titled(StoneField.chemicalComposition)),
        const SizedBox(height: 20),
        _pair(
          _titled(StoneField.cristallineSystem),
          _titled(StoneField.hardness),
        ),
        const SizedBox(height: 20),
        if (stone.otherNames.isNotEmpty || names.isNotEmpty) ...[
          TitleAndDescription(
            title: stone.otherNames.length + names.length == 1
                ? 'Autre nom'
                : 'Autres noms',
            content: stone.otherNames.join(', '),
            mark: stone.marksFor(Stone.otherNamesField),
          ),
          for (final name in names) AdoptedCorrection(name),
          const SizedBox(height: 20),
        ],
        _titled(StoneField.description),
        const SizedBox(height: 30),
        CorrectionsSection(stone: stone, model: widget.corrections),
      ],
    );
  }

  Widget _adopted(StoneField field) =>
      AdoptedCorrection(widget.corrections.adoptedFor(field));

  Widget _titled(StoneField field) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TitleAndDescription(
        title: field.label,
        content: field.of(stone),
        mark: stone.marksFor(field.name),
      ),
      _adopted(field),
    ],
  );

  /// Titre compris, la famille se touche d'un bloc : elle reste ainsi à la
  /// hauteur de la donnée d'à côté.
  Widget _family() {
    const field = StoneField.group;
    final filters = StoneFilters(families: [stone.group]);
    if (stone.group.isEmpty || !widget.others.any(filters.matches)) {
      return _titled(field);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SimilarLink(
          hint: 'Voir les pierres de la même famille',
          onTap: () => widget.onOpenSimilar(filters),
          child: TitleAndDescription(
            title: field.label,
            content: stone.group,
            mark: stone.marksFor(field.name),
            contentStyle: SimilarLink.underlined,
          ),
        ),
        _adopted(field),
      ],
    );
  }

  /// [values] : celles de la donnée, si elles mènent à d'autres pierres.
  Widget _line(
    IconData icon,
    StoneField field, {
    List<SimilarValue> values = const [],
    String hint = '',
  }) => Row(
    children: [
      Icon(icon, color: Colors.white, semanticLabel: field.label),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SimilarLinks(
              values: values,
              others: widget.others,
              hint: hint,
              onOpen: widget.onOpenSimilar,
              mark: stone.marksFor(field.name),
              plain: Text.rich(
                TextSpan(
                  text: field.of(stone),
                  children: [
                    if (stone.marksFor(field.name) case final mark
                        when mark.isNotEmpty)
                      sourceMark(mark),
                  ],
                ),
                style: const TextStyle(color: Colors.white),
              ),
            ),
            _adopted(field),
          ],
        ),
      ),
    ],
  );

  Widget _pair(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: left),
      const SizedBox(width: 20),
      Expanded(child: right),
    ],
  );
}
