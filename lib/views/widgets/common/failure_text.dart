import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/locator.dart';

/// Dit qu'une action a raté, et quoi faire. La communauté d'exemple
/// ([isSample]) reste sur l'appareil : le réseau n'y est pour rien.
String failureText(String what, {required bool isSample}) =>
    !isSample && locator<NetworkStatus>().offline
    ? '$what : tu es hors connexion.'
    : '$what, réessaye.';
