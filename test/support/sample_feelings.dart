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
