/// Les sept chakras, de la base au sommet, à citer dans un ressenti si on veut.
/// C'est une croyance : ils se montrent avec les ressentis, jamais parmi les
/// faits d'une fiche. Les données gardent ces noms : ne plus les renommer, et
/// ne pas reprendre celui d'un `FeelingWord`, compté au même endroit en ligne.
enum Chakra {
  racine('Racine'),
  sacre('Sacré'),
  plexus('Plexus solaire'),
  coeur('Cœur'),
  gorge('Gorge'),
  oeil('Troisième œil'),
  couronne('Couronne');

  const Chakra(this.label);

  final String label;
}
