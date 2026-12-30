/// L'offre gratuite de Firebase, limitée chaque jour en lectures et en
/// écritures. Au-delà, tout est refusé jusqu'à la remise à zéro : le réseau n'y
/// est pour rien, et réessayer tout de suite ne sert à rien.
class DailyQuota {
  DailyQuota({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  DateTime? _backAt;

  /// Quand la communauté revient, si ma dernière demande a été refusée faute
  /// d'offre ; null sinon.
  DateTime? get backAt => _backAt;

  void exhaust() => _backAt = nextReset(_now());

  void clear() => _backAt = null;

  /// Firebase remet les compteurs à zéro « vers minuit, heure du Pacifique »,
  /// donc le plus souvent à 9 h à Paris.
  static DateTime nextReset(DateTime now) {
    final utc = now.toUtc();
    DateTime midnight(int day) {
      final date = DateTime.utc(utc.year, utc.month, day);
      // L'heure d'été y va du deuxième dimanche de mars au premier de novembre,
      // et change à 2 h : ces deux nuits-là, minuit est encore à l'ancienne.
      final summer =
          date.isAfter(_sunday(date.year, DateTime.march, 2)) &&
          !date.isAfter(_sunday(date.year, DateTime.november, 1));
      return date.add(Duration(hours: summer ? 7 : 8));
    }

    final today = midnight(utc.day);
    return today.isAfter(utc) ? today : midnight(utc.day + 1);
  }

  static DateTime _sunday(int year, int month, int rank) {
    final first = DateTime.utc(year, month);
    return first.add(
      Duration(days: (DateTime.sunday - first.weekday) + 7 * (rank - 1)),
    );
  }
}

/// Demander quelque chose à la communauté alors que l'offre du jour est épuisée.
class QuotaException implements Exception {
  const QuotaException();

  @override
  String toString() => 'Offre gratuite épuisée.';
}
