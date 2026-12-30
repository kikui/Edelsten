import 'package:edelsten/core/services/link_opener.dart';
import 'package:edelsten/locator.dart';
import 'package:material_ui/material_ui.dart';

/// Un texte qui ouvre une page quand on appuie dessus.
class LinkLine extends StatelessWidget {
  const LinkLine({super.key, required this.label, required this.url});

  final String label;
  final String url;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await locator<LinkOpener>()(Uri.parse(url));
    } catch (_) {}
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text("Impossible d'ouvrir $url")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      // Sans lui, tout ce qui l'entoure deviendrait le lien.
      container: true,
      link: true,
      child: InkWell(
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: ConstrainedBox(
            // Assez large pour un doigt : « CC0 ».
            constraints: const BoxConstraints(minWidth: 44),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                decoration: TextDecoration.underline,
                decorationColor: Colors.white54,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
