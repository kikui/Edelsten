import 'package:edelsten/core/name_search.dart';

/// Ce qui empêche de publier un texte ou un pseudo. Personne ne relit : ce
/// filtre passe avant l'envoi, et `firebase/firestore.rules` refuse les mêmes
/// [pattern] à qui se passerait de l'appli.
enum TextProblem {
  insult(
    'Pas d’insulte, s’il te plaît.',
    '(^|[^a-zà-ÿœ])('
        'con+ards?|con+as+es?|encul[eé](r|e?s?)|salop(es?|ards?)|salauds?|'
        'putes?|p[eé]tas+es?|poufias+es?|p[eé]d[eé]s?|pds?|tarlouzes?|'
        'tafioles?|gouines?|b[aâ]tards?|bougnoule?s?|n[eéè]gres?|youpins?|'
        'bamboulas?|trous? du cul|(ta|vos) gueules?|'
        'va te faire (foutre|voir)|nique (ta|tes|votre|vos)|fdp|ntm|tg|'
        '(t.es|tu es|vous [eê]tes|gros|sale|petit|pauvre|bande de|'
        'esp[eè]ce de) cons?|(suicide|tue|pends)[ -]toi|'
        'fuck|fucking|motherfuckers?|bitch|bitches|assholes?|niggers?|'
        'niggas?|faggots?|whores?|cunts?'
        ')([^a-zà-ÿœ]|\$)',
  ),
  email(
    'Pas d’adresse mail ni de « @ ».',
    '@ ?[a-z0-9]|[({] ?at ?[)}]|arobase',
  ),
  // Seulement des fins d'adresse qui ne sont pas des mots français : sinon
  // « Je dors bien.De mieux en mieux » serait un lien.
  link(
    'Pas de lien.',
    '://|www[.]|[a-z0-9-][.](com|fr|net|org|info|eu|io|be|ch|co|biz|shop|'
        'xyz|online|store|link|ly|gg|app|tv|ru)([^a-zà-ÿœ]|\$)|'
        '(^|[^a-z0-9])(t|wa|m)[.]me/| (point|dot) (com|fr|net|org)([^a-z]|\$)',
  ),
  phone(
    'Pas de numéro de téléphone.',
    '(^|[^0-9])(0|([+]|00) ?33[ .()0-]*)[ ._-]*[1-9]([ ._-]*[0-9]){8}([^0-9]|\$)|'
        '[+] ?[1-9]([ .()-]*[0-9]){7,13}|'
        '(^|[^0-9])[2-9][0-9]{2}[ .-][0-9]{3}[ .-][0-9]{4}([^0-9]|\$)',
  );

  const TextProblem(this.message, this.pattern);

  /// À montrer sous le champ.
  final String message;

  /// Cherché dans le texte en minuscules. Écrit pour Dart et pour les règles
  /// Firestore à la fois : ni apostrophe, ni barre oblique inverse.
  final String pattern;

  /// Le premier problème de [text], ou null s'il peut être publié.
  static TextProblem? of(String text) {
    final plain = text
        .replaceAll(_invisible, '')
        .replaceAll(_spaces, ' ')
        .toLowerCase();
    final undisguised = _undisguised(plain);
    for (final problem in values) {
      final pattern = _compiled[problem]!;
      if (pattern.hasMatch(text.toLowerCase()) || pattern.hasMatch(plain)) {
        return problem;
      }
      if (problem == insult && undisguised.any(pattern.hasMatch)) {
        return problem;
      }
    }
    return null;
  }

  static final Map<TextProblem, RegExp> _compiled = {
    for (final problem in values) problem: RegExp(problem.pattern),
  };

  static final _invisible = RegExp('[\u00ad\u200b-\u200f\u2060\ufeff]');
  static final _spaces = RegExp(r'\s+');
  static final _repeated = RegExp(r'([a-z])\1{2,}');
  static final _spelled = RegExp(
    r'(^|[^a-z])((?:[a-z][^a-z]{1,2}){2,}[a-z])(?![a-z])',
  );
  static final _notLetters = RegExp('[^a-z]+');
  static const _digits = {
    '0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '@': 'a', r'$': 's', //
  };

  /// Une insulte maquillée, remise en clair : « C0NNNNARD », puis « p.u.t.e ».
  static List<String> _undisguised(String text) {
    final letters = withoutAccents(text)
        .replaceAllMapped(RegExp(r'[01345@$]'), (match) => _digits[match[0]]!)
        .replaceAllMapped(_repeated, (match) => match[1]!);
    return [
      letters,
      letters.replaceAllMapped(
        _spelled,
        (match) => '${match[1]}${match[2]!.replaceAll(_notLetters, '')}',
      ),
    ];
  }
}
