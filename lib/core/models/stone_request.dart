import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/name_search.dart';
import 'package:edelsten/core/text_filter.dart';

/// Une pierre absente du catalogue que des personnes voudraient y lire. Une
/// seule demande par nom, quel que soit qui l'a écrite en premier : la demander
/// de nouveau, c'est la soutenir. Personne n'en est l'auteur.
class StoneRequest {
  const StoneRequest({
    required this.name,
    required this.date,
    this.supports = 1,
    this.supported = false,
    this.hidden = false,
  });

  static const int minNameLength = 3;
  static const int maxNameLength = 40;

  /// Chacun choisit ses préférées : sinon tout serait en tête. Cela borne aussi
  /// ce que mes demandes coûtent à relire.
  static const int maxSupported = 10;

  static const String _letters =
      'A-Za-zàáâäãåçèéêëìíîïñòóôöõùúûüÿœæÀÁÂÄÃÅÇÈÉÊËÌÍÎÏÑÒÓÔÖÕÙÚÛÜŸŒÆ';

  /// Ce qu'un nom peut contenir, recopié tel quel dans les règles Firestore, qui
  /// ne savent pas lire une apostrophe courbe.
  static const String pattern = "^[$_letters][$_letters'0-9 -]*\$";
  static final RegExp _pattern = RegExp(pattern);

  /// Déjà mis en forme par [clean].
  final String name;

  /// Celle de la première demande.
  final DateTime date;

  /// Combien de personnes la demandent, moi compris.
  final int supports;

  /// Vrai si je la demande aussi.
  final bool supported;

  /// Vrai si les signalements l'ont masquée : seuls ceux qui la demandent la
  /// voient encore.
  final bool hidden;

  String get id => idOf(name);

  /// « Œil de faucon » et « œil-de-faucon » : la même demande. Les règles
  /// Firestore font le même calcul.
  static String idOf(String name) => searchKey(name).replaceAll(' ', '-');

  /// Les demandes auxquelles [stone] répond : à son titre, ou à un autre nom.
  static Iterable<String> idsFor(Stone stone) =>
      [stone.title, ...stone.otherNames].map(idOf);

  static final _spaces = RegExp(r'\s+');
  static final _combining = RegExp('[\u0300-\u036f]');

  /// Le nom à montrer à tous, d'après ce qui a été tapé.
  static String clean(String typed) {
    var name = typed
        .replaceAll(_combining, '')
        .replaceAll('’', "'")
        .replaceAll(_spaces, ' ')
        .trim();
    if (name.length > 1 && name == name.toUpperCase()) {
      name = name.toLowerCase();
    }
    return name.isEmpty ? name : name[0].toUpperCase() + name.substring(1);
  }

  /// Ce qui empêche de publier ce nom, à montrer sous le champ, ou null.
  static String? problemOf(String name) =>
      TextProblem.of(name)?.message ??
      (name.isEmpty || _pattern.hasMatch(name)
          ? null
          : 'Un nom de pierre : des lettres, des espaces, des tirets.');

  /// La même, avec ou sans mon soutien.
  StoneRequest withSupport(bool supported) => StoneRequest(
    name: name,
    date: date,
    supports: supports + (supported ? 1 : 0) - (this.supported ? 1 : 0),
    supported: supported,
    hidden: hidden,
  );
}
