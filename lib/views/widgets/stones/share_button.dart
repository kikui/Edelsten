import 'package:edelsten/core/services/stone_sharing.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/views/widgets/common/page_header.dart';
import 'package:edelsten/views/widgets/common/share_or_copy.dart';
import 'package:material_ui/material_ui.dart';

/// Envoie l'adresse web d'une fiche. Absent si l'appli n'a pas d'adresse web.
class ShareButton extends StatelessWidget {
  const ShareButton({super.key, required this.stoneId});

  final String stoneId;

  @override
  Widget build(BuildContext context) {
    final address = locator<StoneSharing>().addressOf(stoneId);
    if (address == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Partager',
      style: PageHeader.button,
      icon: const Icon(Icons.share, color: Colors.white, size: 30),
      onPressed: () => shareOrCopy(
        context,
        address: address,
        copied: 'Adresse de la fiche copiée.',
        failed: 'Copie impossible. Adresse : $address',
      ),
    );
  }
}
