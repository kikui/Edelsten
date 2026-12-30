import 'package:edelsten/core/countries.dart';
import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/models/stone_color.dart';

/// Tranches de l'échelle de Mohs : [min] compris, [max] exclu.
enum HardnessLevel {
  soft('Moins de 5', 0, 5),
  medium('De 5 à moins de 7', 5, 7),
  hard('7 et plus', 7, 11);

  const HardnessLevel(this.label, this.min, this.max);

  final String label;
  final double min;
  final double max;

  /// Une dureté « 5 à 7,5 » est dans toutes les tranches qu'elle touche.
  bool matches(Stone stone) {
    final range = stone.hardnessRange;
    return range != null && range.min < max && range.max >= min;
  }
}

/// Les filtres choisis. Dans une catégorie, une seule valeur suffit ; d'une
/// catégorie à l'autre, tout doit correspondre. Catégorie vide : pas de filtre.
class StoneFilters {
  StoneFilters({
    Iterable<StoneColor> colors = const [],
    Iterable<String> families = const [],
    Iterable<String> countries = const [],
  }) : colors = {...colors},
       families = {...families},
       countries = countries.map(countryOf).toSet();

  /// Les filtres d'une adresse, comme [toQuery] les écrit. Une couleur inconnue
  /// est ignorée.
  factory StoneFilters.fromQuery(Map<String, List<String>> query) =>
      StoneFilters(
        colors: [
          for (final color in StoneColor.values)
            if (query[_color]?.contains(color.name) ?? false) color,
        ],
        families: query[_family] ?? const [],
        countries: query[_country] ?? const [],
      );

  // Dans des adresses déjà partagées : ne plus les renommer.
  static const _color = 'couleur';
  static const _family = 'famille';
  static const _country = 'pays';

  /// De quoi les écrire dans une adresse, sauf la dureté, qu'aucun lien n'ouvre.
  Map<String, List<String>> toQuery() => {
    if (colors.isNotEmpty) _color: [for (final color in colors) color.name],
    if (families.isNotEmpty) _family: [...families],
    if (countries.isNotEmpty) _country: [...countries],
  };

  final Set<StoneColor> colors;
  final Set<HardnessLevel> hardness = {};
  final Set<String> families;

  /// Des pays entiers : « Italie » trouve aussi une pierre de Sardaigne.
  final Set<String> countries;

  int get count =>
      colors.length + hardness.length + families.length + countries.length;

  /// Ajoute les choix de [other] à ceux-ci.
  void addAll(StoneFilters other) {
    colors.addAll(other.colors);
    hardness.addAll(other.hardness);
    families.addAll(other.families);
    countries.addAll(other.countries);
  }

  void clear() {
    colors.clear();
    hardness.clear();
    families.clear();
    countries.clear();
  }

  bool matches(Stone stone) =>
      (colors.isEmpty || stone.colors.any(colors.contains)) &&
      (hardness.isEmpty || hardness.any((level) => level.matches(stone))) &&
      (families.isEmpty || families.contains(stone.group)) &&
      (countries.isEmpty || stone.wholeCountries.any(countries.contains));
}
