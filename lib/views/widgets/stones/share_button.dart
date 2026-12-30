import 'package:edelsten/core/services/stone_sharing.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter/services.dart';
import 'package:edelsten/views/widgets/common/page_header.dart';
import 'package:material_ui/material_ui.dart';

/// Envoie l'adresse web d'une fiche : par le partage du téléphone, sinon en la
/// copiant. Absent si l'appli n'a pas d'adresse web.
class ShareButton extends StatelessWidget {
  const ShareButton({super.key, required this.stoneId});

  final String stoneId;

  Future<void> _share(BuildContext context, Uri address) async {
    final messenger = ScaffoldMessenger.of(context);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    // Rien à attendre avant : un navigateur n'ouvre le partage que juste après
    // l'appui.
    try {
      if (await locator<StoneSharing>().openSheet(address, origin: origin)) {
        return;
      }
    } catch (_) {}
    Widget message = const Text('Adresse de la fiche copiée.');
    try {
      await Clipboard.setData(ClipboardData(text: '$address'));
    } catch (_) {
      message = SelectableText('Copie impossible. Adresse : $address');
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: message));
  }

  @override
  Widget build(BuildContext context) {
    final address = locator<StoneSharing>().addressOf(stoneId);
    if (address == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Partager',
      style: PageHeader.button,
      icon: const Icon(Icons.share, color: Colors.white, size: 30),
      onPressed: () => _share(context, address),
    );
  }
}
