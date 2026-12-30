import 'package:edelsten/core/services/browser_install_stub.dart'
    if (dart.library.js_interop) 'package:edelsten/core/services/browser_install.dart';
import 'package:flutter/foundation.dart';

/// Comment mettre l'appli sur l'écran d'accueil depuis cette page.
enum InstallWay {
  /// Déjà fait, impossible ici, ou version native : ne rien proposer.
  none,

  /// Le navigateur le fait lui-même : [AppInstall.ask].
  button,

  /// iPhone et iPad : seul le menu de partage le permet, à la main.
  shareMenu,
}

/// L'installation de la version web. Change en cours de visite : le navigateur
/// dit quand il est prêt, puis quand c'est fait.
class AppInstall extends ValueNotifier<InstallWay> {
  AppInstall([super.way = InstallWay.none, this._prompt]);

  /// Suit le navigateur.
  factory AppInstall.ofDevice() {
    final install = AppInstall(InstallWay.none, promptInstall);
    followInstall((way) => install.value = way);
    return install;
  }

  final Future<void> Function()? _prompt;

  /// Ouvre la question du navigateur, qui n'accepte de la poser que juste après
  /// un appui, et une seule fois. Refusée, il la repropose quand il veut.
  Future<void> ask() async {
    final asked = _prompt?.call();
    value = InstallWay.none;
    try {
      await asked;
    } catch (_) {
      // Rien à dire : le navigateur n'en veut plus, l'appli marche sans.
    }
  }
}

/// Vrai pour un navigateur d'iPhone ou d'iPad dont le menu de partage sait
/// ajouter à l'écran d'accueil. Un iPad se dit Mac, mais a un écran tactile.
/// Une page ouverte dans une autre appli (réseau social…) n'a pas ce menu, et
/// ne se dit pas « Safari » ; l'appli Google, si.
bool addsFromShareMenu(String userAgent, int touchPoints) {
  final isApple =
      RegExp('iPhone|iPad|iPod').hasMatch(userAgent) ||
      (userAgent.contains('Macintosh') && touchPoints > 1);
  return isApple &&
      userAgent.contains('Safari/') &&
      !userAgent.contains('GSA/');
}
