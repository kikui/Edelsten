import 'dart:js_interop';

import 'package:edelsten/core/services/app_install.dart';
import 'package:web/web.dart';

/// Posé par `web/index.html`, avant l'appli : le navigateur peut proposer
/// l'installation avant qu'elle soit là.
@JS('edelstenInstall')
external _Install? get _install;

extension type _Install(JSObject _) implements JSObject {
  external _InstallPrompt? prompt;
  external JSFunction? onChange;
}

/// L'événement `beforeinstallprompt`, que `package:web` ne connaît pas.
extension type _InstallPrompt(JSObject _) implements JSObject {
  external JSPromise<JSAny?> prompt();
}

extension on Navigator {
  /// Safari seulement.
  external bool? get standalone;
}

/// Dit tout de suite comment installer l'appli, puis à chaque changement.
void followInstall(void Function(InstallWay way) onChange) {
  final navigator = window.navigator;
  if (window.matchMedia('(display-mode: standalone)').matches ||
      navigator.standalone == true) {
    return;
  }
  final byHand = addsFromShareMenu(
    navigator.userAgent,
    navigator.maxTouchPoints,
  );
  void tell() => onChange(
    _install?.prompt != null
        ? InstallWay.button
        : byHand
        ? InstallWay.shareMenu
        : InstallWay.none,
  );
  _install?.onChange = tell.toJS;
  tell();
}

Future<void> promptInstall() async {
  final install = _install;
  final event = install?.prompt;
  // Il ne sert qu'une fois.
  install?.prompt = null;
  await event?.prompt().toDart;
}
