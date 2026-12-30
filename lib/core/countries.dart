/// Les provenances du catalogue plus précises qu'un pays, et leur pays. La
/// fiche garde le nom précis ; seul le filtre par provenance les regroupe.
///
/// Un territoire lointain qui a son propre code de pays (norme ISO 3166-1 :
/// Groenland, Nouvelle-Calédonie, Polynésie française…) reste un choix à lui.
const Map<String, String> countryOfRegion = {
  'Angleterre': 'Royaume-Uni',
  'Écosse': 'Royaume-Uni',
  'Irlande du Nord': 'Royaume-Uni',
  'Pays de Galles': 'Royaume-Uni',
  'Californie': 'États-Unis',
  'Nouveau-Mexique': 'États-Unis',
  'Nouvelle-Écosse': 'Canada',
  'Sardaigne': 'Italie',
  'Sibérie': 'Russie',
};

/// Le pays où se range [place] : « Sardaigne » → « Italie ».
String countryOf(String place) => countryOfRegion[place] ?? place;
