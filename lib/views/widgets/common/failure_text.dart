import 'package:edelsten/core/services/daily_quota.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/views/widgets/common/quota_text.dart';

/// Dit qu'une action a raté, et quoi faire. La communauté d'exemple
/// ([isSample]) reste sur l'appareil : le réseau n'y est pour rien, ni l'offre
/// gratuite. [community] faux : l'action s'adressait à un autre site.
String failureText(
  String what, {
  required bool isSample,
  bool community = true,
}) {
  if (isSample) return '$what, réessaye.';
  if (locator<NetworkStatus>().offline) return '$what : tu es hors connexion.';
  if (locator<DailyQuota>().backAt case final backAt? when community) {
    return '$what : $quotaReached. '
        'Réessaye ${momentText(backAt, link: 'après')}.';
  }
  return '$what, réessaye.';
}
