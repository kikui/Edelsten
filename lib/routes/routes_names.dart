class RoutesNames {
  static const String home = '/';
  static const String stones = '/stones';

  /// L'adresse d'une fiche, à ouvrir, recharger ou partager : `/stones/ruby`.
  static String stone(String stoneId) => '$stones/$stoneId';

  static final RegExp _stone = RegExp('^$stones/([^/?#]+)/?(?:[?#].*)?\$');

  /// La pierre d'une adresse de fiche, ou null si c'en est une autre. Une
  /// majuscule ou un `?…` ajouté par un site au partage n'empêche rien.
  static String? stoneIdOf(String? route) =>
      _stone.firstMatch(route ?? '')?.group(1)?.toLowerCase();

  static const String feelings = '/feelings';
  static const String myFeelings = '/my-feelings';
  static const String requests = '/requests';
  static const String about = '/about';
  static const String notes = '/notes';
  static const String backup = '/backup';
  static const String favoritesStones = '/favorites-stones';
}
