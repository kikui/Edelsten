import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/views/widgets/common/heading.dart';
import 'package:edelsten/views/widgets/common/link_line.dart';
import 'package:edelsten/views/widgets/common/message_text.dart';
import 'package:edelsten/views/widgets/common/title_content.dart';
import 'package:material_ui/material_ui.dart';

/// Les pages dont viennent les données, numérotées comme les renvois de la
/// fiche, puis le crédit des photos.
class SourcesStoneWidget extends StatelessWidget {
  const SourcesStoneWidget({super.key, required this.stone});

  final Stone stone;

  @override
  Widget build(BuildContext context) {
    if (stone.sources.isEmpty) {
      return const Center(child: MessageText('Aucune source.'));
    }
    final accent = TextStyle(
      color: Theme.of(context).colorScheme.secondary,
      fontSize: 15,
    );
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Heading('Données', style: accent),
        for (final (index, source) in stone.sources.indexed)
          LinkLine(label: '[${index + 1}] ${source.title}', url: source.url),
        const SizedBox(height: 15),
        const TitleAndDescription(
          title: '',
          content:
              'Fiche rédigée d’après ces pages, sous licence CC BY-SA 4.0.',
        ),
        if (stone.pictures.isNotEmpty) ...[
          const SizedBox(height: 20),
          Heading('Photos', style: accent),
          for (final picture in stone.pictures)
            LinkLine(
              label: '${picture.author}, ${picture.license}',
              url: picture.url,
            ),
        ],
      ],
    );
  }
}
