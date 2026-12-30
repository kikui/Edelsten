import 'package:edelsten/core/services/browser_network_stub.dart'
    if (dart.library.js_interop) 'package:edelsten/core/services/browser_network.dart';
import 'package:flutter/foundation.dart';

/// Vrai quand l'appareil dit n'avoir aucun réseau. Faux ne promet rien : un
/// Wi-Fi peut ne mener nulle part, et hors du web on ne le sait jamais.
class NetworkStatus extends ValueNotifier<bool> {
  NetworkStatus([super.offline = false]);

  /// Suit le navigateur.
  factory NetworkStatus.ofDevice() {
    final status = NetworkStatus();
    followBrowser((offline) => status.value = offline);
    return status;
  }

  bool get offline => value;
}

/// Demander quelque chose au réseau alors qu'il n'y en a pas.
class OfflineException implements Exception {
  const OfflineException();

  @override
  String toString() => 'Hors connexion.';
}
