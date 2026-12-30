import 'package:edelsten/core/models/stone_picture.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/views/widgets/common/link_line.dart';
import 'package:edelsten/views/widgets/common/message_text.dart';
import 'package:edelsten/views/widgets/stones/stone_image.dart';
import 'package:material_ui/material_ui.dart';

/// Une photo entière et son crédit.
class CreditedPicture extends StatelessWidget {
  const CreditedPicture(this.picture, {super.key, required this.stoneTitle});

  final StonePicture picture;
  final String stoneTitle;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      AspectRatio(
        aspectRatio: 4 / 3,
        child: StoneImage(
          picture.file,
          label: 'Photo : $stoneTitle',
          fit: BoxFit.contain,
          missing: const Center(child: _MissingPicture()),
          loading: const Center(child: MessageText('La photo arrive…')),
        ),
      ),
      PictureCredit(picture),
    ],
  );
}

class _MissingPicture extends StatelessWidget {
  const _MissingPicture();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: locator<NetworkStatus>(),
    builder: (context, offline, child) => MessageText(
      offline
          ? 'Photo à voir une première fois avec du réseau.'
          : 'Photo injoignable.',
    ),
  );
}

/// L'auteur et la licence, qui ouvrent la page de la photo.
class PictureCredit extends StatelessWidget {
  const PictureCredit(this.picture, {super.key});

  final StonePicture picture;

  @override
  Widget build(BuildContext context) => LinkLine(
    label: 'Photo : ${picture.author}, ${picture.license}',
    url: picture.url,
  );
}
