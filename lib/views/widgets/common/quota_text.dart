const _days = [
  'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
];
const _months = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
  'septembre', 'octobre', 'novembre', 'décembre', //
];

/// Pourquoi la communauté ne répond plus, sans accuser le réseau.
const String quotaReached =
    'la limite quotidienne de l’offre gratuite d’Edelsten est atteinte';

/// « jeudi 31 décembre [link] 9 h ». La date entière, pas « demain » : l'écran
/// peut rester ouvert toute la nuit.
String momentText(DateTime moment, {required String link}) {
  final local = moment.toLocal();
  final day = local.day == 1 ? '1er' : '${local.day}';
  final minutes = local.minute == 0
      ? ''
      : ' ${'${local.minute}'.padLeft(2, '0')}';
  return '${_days[local.weekday - 1]} $day ${_months[local.month - 1]} '
      '$link ${local.hour} h$minutes';
}
