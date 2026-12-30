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
  final Set<StoneColor> colors = {};
  final Set<HardnessLevel> hardness = {};
  final Set<String> families = {};

  /// Des pays entiers : « Italie » trouve aussi une pierre de Sardaigne.
  final Set<String> countries = {};

  int get count =>
      colors.length + hardness.length + families.length + countries.length;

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
