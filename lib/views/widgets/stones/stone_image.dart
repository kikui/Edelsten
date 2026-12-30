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
    this.loading,
  });

  final String source;

  /// Pour un lecteur d'écran ; null si le nom de la pierre est écrit à côté.
  final String? label;
  final BoxFit fit;
  final Widget missing;

  /// À la place d'une image prise sur le web, tant qu'elle n'est pas arrivée ;
  /// null : rien. Une image livrée avec l'appli arrive aussitôt.
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    if (source.isEmpty) return missing;
    final shipped = source.startsWith('assets/');
    final loading = shipped ? null : this.loading;
    return Image(
      image: shipped
          ? AssetImage(source)
          : NetworkImage(source) as ImageProvider,
      fit: fit,
      semanticLabel: label,
      excludeFromSemantics: label == null,
      frameBuilder: loading == null
          ? null
          : (_, image, frame, _) => frame == null ? loading : image,
      errorBuilder: (_, _, _) => missing,
    );
  }
}
