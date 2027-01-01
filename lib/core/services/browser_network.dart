import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart';

/// Dit tout de suite si le navigateur est hors connexion, puis à chaque
/// changement, tant que la page est ouverte.
void followBrowser(void Function(bool offline) onChange) {
  Timer? again;
  void tell([Event? _]) {
    final offline = !window.navigator.onLine;
    again?.cancel();
    // Firefox, piloté par Playwright, n'annonce pas le retour du réseau à une
    // page ouverte sans lui. Relire ne demande rien au réseau.
    again = offline ? Timer(const Duration(seconds: 3), tell) : null;
    onChange(offline);
  }

  tell();
  window.addEventListener('online', tell.toJS);
  window.addEventListener('offline', tell.toJS);
}
