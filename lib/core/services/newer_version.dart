import 'dart:js_interop';

@JS('edelstenReloadIfReplaced')
external JSFunction? get _reloadIfReplaced;

/// Un fichier livré avec l'appli manque en ligne : si une autre version vient
/// d'être publiée, `web/index.html` recharge la page, une seule fois.
void reloadIfReplaced() => _reloadIfReplaced?.callAsFunction();
