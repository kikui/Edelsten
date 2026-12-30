import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoLocalizationFr, CupertinoLocalizations;
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show WidgetsLocalizationFr;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Ce que Flutter dit lui-même (« Fermer », « Onglet 1 sur 5 »), en français
/// seulement : `GlobalMaterialLocalizations.delegates` ferait télécharger toutes
/// les langues à la version web.
///
/// Les formats de date restent anglais : l'appli n'a pas de calendrier, et ceux
/// d'`intl` pèsent lourd eux aussi. En ajouter un = appeler
/// `initializeDateFormatting('fr')`, puis donner `'fr'` aux formats.
final List<LocalizationsDelegate<dynamic>> frenchDelegates = [
  _French<MaterialLocalizations>(
    () => MaterialLocalizationFr(
      fullYearFormat: DateFormat.y(),
      compactDateFormat: DateFormat.yMd(),
      shortDateFormat: DateFormat.yMMMd(),
      mediumDateFormat: DateFormat.MMMEd(),
      longDateFormat: DateFormat.yMMMMEEEEd(),
      yearMonthFormat: DateFormat.yMMMM(),
      shortMonthDayFormat: DateFormat.MMMd(),
      decimalFormat: NumberFormat.decimalPattern('fr'),
      twoDigitZeroPaddedFormat: NumberFormat('00', 'fr'),
    ),
  ),
  _French<CupertinoLocalizations>(
    () => CupertinoLocalizationFr(
      fullYearFormat: DateFormat.y(),
      dayFormat: DateFormat.d(),
      weekdayFormat: DateFormat.E(),
      mediumDateFormat: DateFormat.MMMEd(),
      singleDigitHourFormat: DateFormat('HH'),
      singleDigitMinuteFormat: DateFormat.m(),
      doubleDigitMinuteFormat: DateFormat('mm'),
      singleDigitSecondFormat: DateFormat.s(),
      decimalFormat: NumberFormat.decimalPattern('fr'),
    ),
  ),
  _French<WidgetsLocalizations>(() => const WidgetsLocalizationFr()),
];

class _French<T> extends LocalizationsDelegate<T> {
  const _French(this._create);

  final T Function() _create;

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'fr';

  @override
  Future<T> load(Locale locale) => SynchronousFuture(_create());

  @override
  bool shouldReload(_French<T> old) => false;
}
