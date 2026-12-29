import 'package:edelsten/views/widgets/common/message_text.dart';
import 'package:edelsten/views/widgets/stones/stone_image.dart';
import 'package:material_ui/material_ui.dart';

class PicturesStoneWidget extends StatelessWidget {
  const PicturesStoneWidget({super.key, required this.pictures});

  final List<String> pictures;

  @override
  Widget build(BuildContext context) {
    if (pictures.isEmpty) {
      return const Center(child: MessageText('Aucune photo.'));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(20),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: pictures.length,
      itemBuilder: (context, index) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: StoneImage(pictures[index]),
      ),
    );
  }
}
