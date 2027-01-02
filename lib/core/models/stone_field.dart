import 'package:edelsten/core/models/stone.dart';

/// Ce que la communauté peut proposer sur une fiche : corriger une donnée
/// ([facts], sous son nom de [Stone.sourcedFields]), ajouter un autre nom
/// ([otherNames], sous [Stone.otherNamesField]) ou une [picture]. Ne plus
/// renommer : les corrections le gardent.
enum StoneField {
  description('Aspect'),
  ethymology('Étymologie'),
  colors('Couleurs'),
  hardness('Dureté'),
  group('Famille'),
  cristallineSystem('Système cristallin'),
  chemicalComposition('Composition chimique'),
  countries('Provenance'),
  otherNames('Autre nom'),
  picture('Photo');

  const StoneField(this.label);

  final String label;

  /// Les données de la fiche, sans la photo.
  static final List<StoneField> facts = [
    for (final field in values)
      if (field != picture) field,
  ];

  /// Ce qu'en dit la fiche livrée ; rien pour la photo, qui s'ajoute aux autres.
  String of(Stone stone) => switch (this) {
    description => stone.description,
    ethymology => stone.ethymology,
    colors => stone.colors.map((color) => color.label).join(', '),
    hardness => stone.hardness,
    group => stone.group,
    cristallineSystem => stone.cristallineSystem,
    chemicalComposition => stone.chemicalComposition,
    countries => stone.countries.join(', '),
    otherNames => stone.otherNames.join(', '),
    picture => '',
  };
}
