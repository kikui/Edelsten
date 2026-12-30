import 'dart:js_interop';

import 'package:web/web.dart';

/// Dit tout de suite si le navigateur est hors connexion, puis à chaque
/// changement, tant que la page est ouverte.
void followBrowser(void Function(bool offline) onChange) {
  void tell([Event? _]) => onChange(!window.navigator.onLine);
  tell();
  window.addEventListener('online', tell.toJS);
  window.addEventListener('offline', tell.toJS);
}
