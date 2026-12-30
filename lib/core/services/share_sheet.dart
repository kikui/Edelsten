import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

/// Ouvre le partage du téléphone, pour une adresse ou un texte ; faux sur un
/// ordinateur, où copier est plus direct. Le refermer sans rien choisir n'est
/// pas un échec. [origin] : le bouton, d'où part le menu sur un iPad.
Future<bool> openShareSheet({Uri? address, String? text, Rect? origin}) async {
  final isPhone = switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => true,
    _ => false,
  };
  if (!isPhone) return false;
  await SharePlus.instance.share(
    ShareParams(
      uri: address,
      text: text,
      sharePositionOrigin: origin,
      // Sans partage dans ce navigateur : une erreur, pas un mail.
      mailToFallbackEnabled: false,
    ),
  );
  return true;
}
