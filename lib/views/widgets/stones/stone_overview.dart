import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/views/widgets/common/title_content.dart';
import 'package:material_ui/material_ui.dart';

class OverviewStoneWidget extends StatelessWidget {
  const OverviewStoneWidget({super.key, required this.stone});

  final Stone stone;

  @override
  Widget build(BuildContext context) {
    return ListView(
      // En bas, la place du bouton des commentaires.
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
      children: [
        _line(Icons.language, stone.countries.join(', ')),
        const SizedBox(height: 10),
        _line(Icons.brush, stone.ethymology),
        const SizedBox(height: 25),
        _pair(
          TitleAndDescription(title: 'Groupe', content: stone.group),
          TitleAndDescription(
            title: 'Composition chimique',
            content: stone.chemicalComposition,
          ),
        ),
        const SizedBox(height: 20),
        _pair(
          TitleAndDescription(
            title: 'Système cristallin',
            content: stone.cristallineSystem,
          ),
          TitleAndDescription(title: 'Dureté', content: stone.hardness),
        ),
        const SizedBox(height: 20),
        Text(stone.description, style: const TextStyle(color: Colors.white)),
      ],
    );
  }

  Widget _line(IconData icon, String text) => Row(
    children: [
      Icon(icon, color: Colors.white),
      const SizedBox(width: 10),
      Expanded(
        child: Text(text, style: const TextStyle(color: Colors.white)),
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
