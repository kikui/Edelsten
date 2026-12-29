import 'package:edelsten/core/models/stone.dart';

/// Une donnée de la fiche qu'on peut corriger, sous son nom dans le catalogue
/// ([Stone.sourcedFields]). Ne plus renommer : les corrections le gardent.
enum StoneField {
  description('Aspect'),
  ethymology('Étymologie'),
  colors('Couleurs'),
  hardness('Dureté'),
  group('Famille'),
  cristallineSystem('Système cristallin'),
  chemicalComposition('Composition chimique'),
  countries('Provenance');

  const StoneField(this.label);

  final String label;

  /// Ce qu'en dit la fiche livrée.
  String of(Stone stone) => switch (this) {
    description => stone.description,
    ethymology => stone.ethymology,
    colors => stone.colors.map((color) => color.label).join(', '),
    hardness => stone.hardness,
    group => stone.group,
    cristallineSystem => stone.cristallineSystem,
    chemicalComposition => stone.chemicalComposition,
    countries => stone.countries.join(', '),
  };
}
