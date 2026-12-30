import 'dart:convert';

/// Deux ressentis sur le rubis, aucun ailleurs, au format de la communauté
/// d'exemple livrée.
final String sampleFeelings = jsonEncode({
  'ruby': [
    {
      'author': 'Peu',
      'words': ['joie'],
      'date': '2026-05-02',
      'votes': 1,
    },
    {
      'author': 'Beaucoup',
      'words': ['energie', 'courage'],
      'text': 'Elle me réveille.',
      'date': '2026-04-01',
      'votes': 7,
    },
  ],
});

/// Les mêmes, dont l'un cite des chakras.
final String sampleChakras = sampleFeelings.replaceFirst(
  '"words":["energie","courage"]',
  '"words":["energie","courage"],"chakras":["coeur","oeil"]',
);

/// De quoi voir revenir des mots et un chakra entre le rubis, l'améthyste et
/// l'émeraude : « calme » sur les trois, « courage » et « Cœur » sur deux.
/// « Sommeil » n'est une tendance que sur l'améthyste : une seule personne le
/// dit de l'émeraude. Le quartz sert à vérifier qu'un autre ne compte pas.
final String sampleRecurring = jsonEncode({
  'ruby': [
    _feeling('Ara', ['calme', 'courage'], votes: 3, chakras: ['coeur']),
  ],
  'amethyst': [
    _feeling('Bela', ['calme', 'sommeil'], votes: 2, chakras: ['coeur']),
  ],
  'emerald': [
    _feeling('Caro', ['calme', 'courage'], votes: 1),
    _feeling('Dino', ['sommeil']),
  ],
  'quartz': [
    _feeling('Elia', ['joie', 'courage'], votes: 4, chakras: ['gorge']),
  ],
});

Map<String, dynamic> _feeling(
  String author,
  List<String> words, {
  int votes = 0,
  List<String> chakras = const [],
}) => {
  'author': author,
  'words': words,
  'chakras': chakras,
  'date': '2026-05-02',
  'votes': votes,
};
