import 'package:material_ui/material_ui.dart';

/// L'image d'une pierre, livrée avec l'appli (`assets/…`) ou prise sur le web.
/// Absente ou injoignable : [missing], par défaut rien, le fond de l'écran reste
/// visible.
class StoneImage extends StatelessWidget {
  const StoneImage(
    this.source, {
    super.key,
    this.label,
    this.fit = BoxFit.cover,
    this.missing = const SizedBox.shrink(),
  });

  final String source;

  /// Pour un lecteur d'écran ; null si le nom de la pierre est écrit à côté.
  final String? label;
  final BoxFit fit;
  final Widget missing;

  @override
  Widget build(BuildContext context) {
    if (source.isEmpty) return missing;
    return Image(
      image: source.startsWith('assets/')
          ? AssetImage(source)
          : NetworkImage(source) as ImageProvider,
      fit: fit,
      semanticLabel: label,
      excludeFromSemantics: label == null,
      errorBuilder: (_, _, _) => missing,
    );
  }
}
