import 'package:edelsten/core/countries.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/name_search.dart';
import 'package:flutter_test/flutter_test.dart';

Stone _stone(
  String title, {
  String hardness = '',
  String group = '',
  List<StoneColor> colors = const [],
  List<String> countries = const [],
}) => Stone(
  id: title,
  title: title,
  hardness: hardness,
  group: group,
  colors: colors,
  countries: countries,
);

List<String> _titles(Iterable<Stone> stones) =>
    stones.map((stone) => stone.title).toList();

void main() {
  final names = [
    for (final title in [
      'Cristal de quartz',
      'Émeraude',
      'Métaquartzite',
      'Œil-de-tigre',
      'Quartz',
      'Quartz rose',
    ])
      _stone(title),
  ];

  test('le nom se cherche sans accent, majuscule ni tiret', () {
    expect(_titles(searchByName(names, 'emeraude')), ['Émeraude']);
    expect(_titles(searchByName(names, 'E\u0301MER')), ['Émeraude']);
    expect(_titles(searchByName(names, ' oeil de  tigre ')), ['Œil-de-tigre']);
    expect(_titles(searchByName(names, 'tigre œil')), ['Œil-de-tigre']);
    expect(searchByName(names, '  '), hasLength(names.length));
    expect(searchByName(names, '?'), isEmpty);
  });

  test('les suggestions commencent par les noms les plus proches', () {
    expect(_titles(suggestByName(names, 'qua')), [
      'Quartz',
      'Quartz rose',
      'Cristal de quartz',
      'Métaquartzite',
    ]);
    expect(suggestByName(names, 'qua', limit: 2), hasLength(2));
    expect(suggestByName(names, ''), isEmpty);
    expect(suggestByName(names, 'émeraude'), isEmpty);
    // « Quartz » est complet, mais d'autres noms le prolongent.
    expect(suggestByName(names, 'quartz'), isNotEmpty);
  });

  test('la dureté affichée se lit en nombres', () {
    expect(_stone('a', hardness: '7').hardnessRange, (min: 7, max: 7));
    expect(_stone('a', hardness: '7,5 à 8').hardnessRange, (min: 7.5, max: 8));
    expect(_stone('a', hardness: 'inconnue').hardnessRange, isNull);
  });

  test('les tranches de dureté se suivent sans trou', () {
    List<HardnessLevel> levels(String hardness) => [
      for (final level in HardnessLevel.values)
        if (level.matches(_stone('a', hardness: hardness))) level,
    ];
    expect(levels('4,9'), [HardnessLevel.soft]);
    expect(levels('5'), [HardnessLevel.medium]);
    expect(levels('6,5 à 7'), [HardnessLevel.medium, HardnessLevel.hard]);
    expect(levels('10'), [HardnessLevel.hard]);
    expect(levels(''), isEmpty);
  });

  test('les filtres : une valeur par catégorie, toutes les catégories', () {
    final stones = [
      _stone(
        'Rubis',
        hardness: '9',
        group: 'Oxydes',
        colors: [StoneColor.rouge],
      ),
      _stone(
        'Grenat',
        hardness: '6,5 à 7,5',
        group: 'Silicates',
        colors: [StoneColor.rouge, StoneColor.vert],
      ),
      _stone(
        'Malachite',
        hardness: '3,5 à 4',
        group: 'Carbonates',
        colors: [StoneColor.vert],
      ),
    ];
    final filters = StoneFilters();
    List<String> found() => _titles(stones.where(filters.matches));
    expect(found(), hasLength(3));
    filters.colors.add(StoneColor.rouge);
    expect(found(), ['Rubis', 'Grenat']);
    filters.colors.add(StoneColor.vert);
    expect(found(), hasLength(3));
    filters.hardness.add(HardnessLevel.hard);
    expect(found(), ['Rubis', 'Grenat']);
    filters.families.add('Silicates');
    expect(found(), ['Grenat']);
    expect(filters.count, 4);
    filters.clear();
    expect(found(), hasLength(3));
  });

  test('la provenance : une région se range sous son pays', () {
    final stones = [
      _stone('Azurite', countries: ['France', 'Sardaigne']),
      _stone('Hématite', countries: ['Angleterre', 'Écosse', 'Italie']),
      _stone('Jais', countries: ['Pays de Galles']),
      _stone('Perle', countries: ['Polynésie française']),
      _stone('Inconnue'),
    ];
    expect(countryOf('Sardaigne'), 'Italie');
    expect(countryOf('Italie'), 'Italie');
    expect(stones[1].wholeCountries, {'Royaume-Uni', 'Italie'});
    // La fiche garde la précision.
    expect(StoneField.countries.of(stones[0]), 'France, Sardaigne');

    final filters = StoneFilters()..countries.add('Italie');
    List<String> found() => _titles(stones.where(filters.matches));
    expect(found(), ['Azurite', 'Hématite']);
    filters.countries.add('Royaume-Uni');
    expect(found(), ['Azurite', 'Hématite', 'Jais']);
    expect(filters.count, 2);
    filters.clear();
    expect(found(), hasLength(5));
    // Un territoire lointain n'est pas confondu avec la métropole.
    filters.countries.add('France');
    expect(found(), ['Azurite']);
  });
}
