import 'dart:async';

import 'package:edelsten/core/services/lacking_pictures.dart';
import 'package:edelsten/locator.dart';
import 'package:material_ui/material_ui.dart';

/// L'image d'une pierre, livrée avec l'appli (`assets/…`) ou prise sur le web.
/// Absente ou injoignable : [missing], par défaut rien, le fond de l'écran reste
/// visible. Redemandée quand le réseau revient ([LackingPictures]).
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
    final pictures = locator<LackingPictures>();
    return ListenableBuilder(
      listenable: pictures,
      builder: (context, _) => Image(
        // Une autre pierre : rien de l'image d'avant ne doit rester.
        key: ValueKey(source),
        image: RetriedImage(
          shipped ? AssetImage(source) : NetworkImage(source) as ImageProvider,
          attempt: pictures.attemptOf(source),
          onFailed: () => pictures.add(source),
        ),
        // Redemandée, celle qui est là reste jusqu'à l'arrivée de la nouvelle.
        gaplessPlayback: true,
        fit: fit,
        semanticLabel: label,
        excludeFromSemantics: label == null,
        frameBuilder: loading == null
            ? null
            : (_, image, frame, _) => frame == null ? loading : image,
        errorBuilder: (_, _, _) => missing,
      ),
    );
  }
}

/// La même image, demandée de nouveau quand [attempt] change : Flutter garde
/// sinon en mémoire ce qu'il a reçu la première fois.
@immutable
class RetriedImage extends ImageProvider<(Object, int)> {
  const RetriedImage(this.image, {required this.attempt, this.onFailed});

  final ImageProvider image;
  final int attempt;
  final VoidCallback? onFailed;

  @override
  Future<(Object, int)> obtainKey(ImageConfiguration configuration) =>
      image.obtainKey(configuration).then((key) => (key, attempt));

  @override
  ImageStreamCompleter loadImage(
    (Object, int) key,
    ImageDecoderCallback decode,
  ) {
    final completer = image.loadImage(key.$1, decode);
    completer.addEphemeralErrorListener((_, _) {
      // Un échec ne se garde pas : la remontrer la redemande.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
      onFailed?.call();
    });
    return completer;
  }

  @override
  bool operator ==(Object other) =>
      other is RetriedImage && other.image == image && other.attempt == attempt;

  @override
  int get hashCode => Object.hash(image, attempt);
}
