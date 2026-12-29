import 'package:edelsten/core/models/correction.dart';

/// L'adresse d'une source. Personne ne relit : seuls des sites de référence
/// sont acceptés, sinon une correction serait un moyen de publier un lien.
abstract final class SourceUrl {
  /// Leurs sous-domaines aussi. `firebase/firestore.rules` a la même liste.
  static const List<String> sites = [
    'wikipedia.org',
    'wiktionary.org',
    'wikisource.org',
    'mindat.org',
    'gemdat.org',
    'webmineral.com',
    'handbookofmineralogy.org',
    'gia.edu',
    'usgs.gov',
    'mnhn.fr',
    'cnrtl.fr',
    'larousse.fr',
    'universalis.fr',
    'britannica.com',
  ];

  /// Écrit pour Dart et pour les règles à la fois, comme `TextProblem.pattern`.
  static final String pattern =
      'https://([a-z0-9-]+[.])*(${sites.map((site) => site.replaceAll('.', '[.]')).join('|')})/[!-~]+';

  static final RegExp _valid = RegExp('^$pattern\$');

  /// L'adresse à publier pour ce qui a été tapé ou collé (`https://` peut
  /// manquer, les accents sont encodés), ou null si elle n'est pas acceptée.
  static String? parse(String text) {
    var typed = text.trim();
    if (!typed.contains('://')) typed = 'https://$typed';
    final uri = Uri.tryParse(typed);
    if (uri == null) return null;
    // `Uri` met déjà le site en minuscules et encode les accents.
    final url = '$uri';
    return url.length <= Correction.maxSourceLength && _valid.hasMatch(url)
        ? url
        : null;
  }

  /// Le site, à montrer à la place d'une longue adresse.
  static String siteOf(String url) => Uri.parse(url).host;
}
