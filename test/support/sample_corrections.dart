import 'dart:convert';

const String _page = 'https://fr.wikipedia.org/wiki/Exemple';

/// Sur le rubis : une correction à une approbation de se montrer, et une déjà
/// approuvée. Rien ailleurs.
final String sampleCorrections = jsonEncode([
  {
    'stone': 'ruby',
    'field': 'hardness',
    'value': '8,9',
    'source': _page,
    'author': 'Presque',
    'date': '2026-05-02',
    'approvals': 2,
  },
  {
    'stone': 'ruby',
    'field': 'countries',
    'value': 'Birmanie, Mozambique, Kenya',
    'source': _page,
    'author': 'Approuvée',
    'date': '2026-04-01',
    'approvals': 5,
  },
]);
