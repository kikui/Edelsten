import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/views/widgets/common/title_content.dart';
import 'package:material_ui/material_ui.dart';

class OverviewStoneWidget extends StatelessWidget {
  const OverviewStoneWidget({super.key, required this.stone});

  final Stone stone;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _line(Icons.language, stone.countries.join(', '), 'countries'),
        const SizedBox(height: 10),
        _line(Icons.brush, stone.ethymology, 'ethymology'),
        const SizedBox(height: 10),
        _line(
          Icons.palette,
          stone.colors.map((color) => color.label).join(', '),
          'colors',
        ),
        const SizedBox(height: 25),
        _pair(
          TitleAndDescription(
            title: 'Famille',
            content: stone.group,
            mark: stone.marksFor('group'),
          ),
          TitleAndDescription(
            title: 'Composition chimique',
            content: stone.chemicalComposition,
            mark: stone.marksFor('chemicalComposition'),
          ),
        ),
        const SizedBox(height: 20),
        _pair(
          TitleAndDescription(
            title: 'Système cristallin',
            content: stone.cristallineSystem,
            mark: stone.marksFor('cristallineSystem'),
          ),
          TitleAndDescription(
            title: 'Dureté',
            content: stone.hardness,
            mark: stone.marksFor('hardness'),
          ),
        ),
        const SizedBox(height: 20),
        TitleAndDescription(
          title: 'Aspect',
          content: stone.description,
          mark: stone.marksFor('description'),
        ),
      ],
    );
  }

  Widget _line(IconData icon, String text, String field) => Row(
    children: [
      Icon(icon, color: Colors.white),
      const SizedBox(width: 10),
      Expanded(
        child: Text.rich(
          TextSpan(
            text: text,
            children: [
              if (stone.marksFor(field).isNotEmpty)
                sourceMark(stone.marksFor(field)),
            ],
          ),
          style: const TextStyle(color: Colors.white),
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
