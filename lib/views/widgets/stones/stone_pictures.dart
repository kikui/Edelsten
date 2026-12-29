import 'package:edelsten/core/models/stone_picture.dart';
import 'package:edelsten/views/widgets/common/link_line.dart';
import 'package:edelsten/views/widgets/common/message_text.dart';
import 'package:edelsten/views/widgets/stones/stone_image.dart';
import 'package:material_ui/material_ui.dart';

/// Les photos entières, chacune avec son crédit.
class PicturesStoneWidget extends StatelessWidget {
  const PicturesStoneWidget({super.key, required this.pictures});

  final List<StonePicture> pictures;

  @override
  Widget build(BuildContext context) {
    if (pictures.isEmpty) {
      return const Center(child: MessageText('Aucune photo.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: pictures.length,
      itemBuilder: (context, index) {
        final picture = pictures[index];
        return Column(
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: StoneImage(picture.file, fit: BoxFit.contain),
            ),
            LinkLine(
              label: 'Photo : ${picture.author}, ${picture.license}',
              url: picture.url,
            ),
          ],
        );
      },
    );
  }
}
