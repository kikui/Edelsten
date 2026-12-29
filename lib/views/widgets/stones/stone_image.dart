import 'package:material_ui/material_ui.dart';

/// L'image d'une pierre, livrée avec l'appli (`assets/…`) ou prise sur le web.
/// Absente ou injoignable : rien, le fond de l'écran reste visible.
class StoneImage extends StatelessWidget {
  const StoneImage(this.source, {super.key, this.fit = BoxFit.cover});

  final String source;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (source.isEmpty) return const SizedBox.shrink();
    return Image(
      image: source.startsWith('assets/')
          ? AssetImage(source)
          : NetworkImage(source) as ImageProvider,
      fit: fit,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }
}
