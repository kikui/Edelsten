import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/corrections_model.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:edelsten/views/widgets/stones/credited_picture.dart';
import 'package:edelsten/views/widgets/stones/stone_corrections.dart';
import 'package:material_ui/material_ui.dart';

/// Les photos entières, chacune avec son crédit : celles de la fiche, celles que
/// la communauté a approuvées, puis toutes celles qu'elle propose.
class PicturesStoneWidget extends StatefulWidget {
  const PicturesStoneWidget({
    super.key,
    required this.stone,
    required this.corrections,
  });

  final Stone stone;
  final CorrectionsModel corrections;

  @override
  State<PicturesStoneWidget> createState() => _PicturesStoneWidgetState();
}

class _PicturesStoneWidgetState extends State<PicturesStoneWidget> {
  @override
  void initState() {
    super.initState();
    widget.corrections.open(widget.stone);
  }

  @override
  Widget build(BuildContext context) {
    final pictures = widget.stone.pictures;
    final adopted = widget.corrections.adoptedPictures;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (pictures.isEmpty && adopted.isEmpty)
          const Center(child: MessageText('Aucune photo.')),
        for (final picture in pictures)
          CreditedPicture(picture, stoneTitle: widget.stone.title),
        for (final correction in adopted) ...[
          const SizedBox(height: 12),
          Text(
            'Selon la communauté (${correction.approvals} approbations)',
            style: CommunityPanel.small,
          ),
          CreditedPicture(correction.picture!, stoneTitle: widget.stone.title),
        ],
        const SizedBox(height: 20),
        CorrectionsSection(
          // Une photo approuvée la décale : sans clé, les photos ouvertes se
          // refermeraient.
          key: const ValueKey('proposées'),
          stone: widget.stone,
          model: widget.corrections,
          pictures: true,
        ),
      ],
    );
  }
}
