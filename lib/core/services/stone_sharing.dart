import 'package:edelsten/routes/routes_names.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

/// Où l'appli est en ligne, donné à la compilation : une version pour
/// téléphone ne peut pas le deviner.
const String _webAddress = String.fromEnvironment('WEB_ADDRESS');

/// L'adresse web des fiches, et le partage du téléphone.
class StoneSharing {
  /// [site] : l'adresse de l'appli. Par défaut, celle de la page ouverte.
  StoneSharing({Uri? site})
    : _site = site ?? (kIsWeb ? Uri.base : Uri.tryParse(_webAddress));

  final Uri? _site;

  /// L'adresse complète d'une fiche, ou null si l'appli n'en a pas.
  Uri? addressOf(String stoneId) {
    final site = _site;
    if (site == null || !(site.isScheme('https') || site.isScheme('http'))) {
      return null;
    }
    // Sans le « ?… » qu'un site a pu ajouter au lien reçu.
    return Uri.parse(
      '${site.origin}${site.path}#${RoutesNames.stone(stoneId)}',
    );
  }

  /// Ouvre le partage du téléphone ; faux sur un ordinateur, où copier est
  /// plus direct. Le refermer sans rien choisir n'est pas un échec.
  /// [origin] : le bouton, d'où part le menu sur un iPad.
  Future<bool> openSheet(Uri address, {Rect? origin}) async {
    final isPhone = switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS => true,
      _ => false,
    };
    if (!isPhone) return false;
    await SharePlus.instance.share(
      ShareParams(
        uri: address,
        sharePositionOrigin: origin,
        // Sans partage dans ce navigateur : une erreur, pas un mail.
        mailToFallbackEnabled: false,
      ),
    );
    return true;
  }
}
