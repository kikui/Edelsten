import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/viewmodels/corrections_model.dart';
import 'package:edelsten/views/widgets/common/title_content.dart';
import 'package:edelsten/views/widgets/stones/stone_corrections.dart';
import 'package:material_ui/material_ui.dart';

/// Les données de la fiche, chacune avec ses sources et, dessous, la correction
/// que la communauté a approuvée ; puis toutes les corrections proposées.
class OverviewStoneWidget extends StatefulWidget {
  const OverviewStoneWidget({
    super.key,
    required this.stone,
    required this.corrections,
  });

  final Stone stone;
  final CorrectionsModel corrections;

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
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _line(Icons.language, StoneField.countries),
        const SizedBox(height: 10),
        _line(Icons.brush, StoneField.ethymology),
        const SizedBox(height: 10),
        _line(Icons.palette, StoneField.colors),
        const SizedBox(height: 25),
        _pair(StoneField.group, StoneField.chemicalComposition),
        const SizedBox(height: 20),
        _pair(StoneField.cristallineSystem, StoneField.hardness),
        const SizedBox(height: 20),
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

  Widget _line(IconData icon, StoneField field) => Row(
    children: [
      Icon(icon, color: Colors.white, semanticLabel: field.label),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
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
            _adopted(field),
          ],
        ),
      ),
    ],
  );

  Widget _pair(StoneField left, StoneField right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: _titled(left)),
      const SizedBox(width: 20),
      Expanded(child: _titled(right)),
    ],
  );
}
