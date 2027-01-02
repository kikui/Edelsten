import 'dart:convert';

/// Cinq fiches d'exemple, au format du catalogue livré : les tests des écrans
/// ne changent pas quand le vrai catalogue grandit.
final String sampleCatalog = jsonEncode([
  {
    ..._stone('amethyst', 'Améthyste', ['violet'], '7', 'Silicates'),
    // Avec le rubis, plus de pays que les filtres n'en montrent d'emblée.
    'countries': [
      'Allemagne', 'Australie', 'Bolivie', 'Brésil', 'Canada', 'Corée du Sud',
      'Écosse',
      'France',
      'Mexique',
      'Namibie',
      'République démocratique du Congo',
      'Russie', 'Zambie', //
    ],
  },
  _stone('emerald', 'Émeraude', ['vert'], '7,5 à 8', 'Silicates'),
  _stone('obsidian', 'Obsidienne', ['noir', 'gris'], '5 à 5,5', 'Roches'),
  _stone('quartz', 'Quartz', ['incolore', 'blanc'], '7', 'Silicates'),
  {
    ..._stone('ruby', 'Rubis', ['rouge'], '9', 'Oxydes'),
    'otherNames': ['Corindon rouge'],
    'chemicalComposition': 'Al2O3',
    'countries': ['Birmanie', 'Mozambique'],
    'histories': [
      {
        'title': 'Le premier laser',
        'period': '1960',
        'description': 'Le tout premier laser utilisait un rubis.',
        'source': 'https://exemple.test/ruby',
      },
    ],
  },
]);

/// Le même, où chaque pierre est entrée il y a tant de jours ; sans date, celles
/// que [daysAgo] ne dit pas.
String datedCatalog(Map<String, int> daysAgo) {
  final now = DateTime.now();
  final today = DateTime.utc(now.year, now.month, now.day);
  return jsonEncode([
    for (final stone in jsonDecode(sampleCatalog) as List)
      {
        ...stone as Map<String, dynamic>,
        if (daysAgo[stone['id']] case final days?)
          'added': today
              .subtract(Duration(days: days))
              .toIso8601String()
              .substring(0, 10),
      },
  ]);
}

Map<String, dynamic> _stone(
  String id,
  String title,
  List<String> colors,
  String hardness,
  String group,
) => {
  'id': id,
  'title': title,
  'overview': 'Une pierre d’exemple',
  'colors': colors,
  'hardness': hardness,
  'group': group,
  'sources': [
    {
      'title': 'Page d’exemple',
      'url': 'https://exemple.test/$id',
      'fields': ['colors', 'hardness', 'group'],
    },
  ],
  'pictures': [
    {
      'file': 'assets/images/stones/$id.jpg',
      'author': 'Auteur d’exemple',
      'license': 'CC0',
      'url': 'https://exemple.test/photo/$id',
    },
  ],
};
