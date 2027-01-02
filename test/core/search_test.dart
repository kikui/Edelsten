import 'package:edelsten/core/countries.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/name_search.dart';
import 'package:flutter_test/flutter_test.dart';

Stone _stone(
  String title, {
  List<String> otherNames = const [],
  String hardness = '',
  String group = '',
  List<StoneColor> colors = const [],
  List<String> countries = const [],
}) => Stone(
  id: title,
  title: title,
  otherNames: otherNames,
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
    expect(_titles(searchByName(names, 'emeraude').stones), ['Émeraude']);
    expect(_titles(searchByName(names, 'E\u0301MER').stones), ['Émeraude']);
    expect(_titles(searchByName(names, ' oeil de  tigre ').stones), [
      'Œil-de-tigre',
    ]);
    expect(_titles(searchByName(names, 'tigre œil').stones), ['Œil-de-tigre']);
    expect(searchByName(names, '  ').stones, hasLength(names.length));
    expect(searchByName(names, '?').stones, isEmpty);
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

  group('une faute de frappe', () {
    final stones = [
      _stone('Améthyste'),
      _stone('Amétrine'),
      _stone('Lapis-lazuli'),
      _stone('Malachite'),
      _stone('Œil-de-tigre'),
      _stone('Onyx'),
      _stone('Saphir'),
      _stone('Tourmaline noire', otherNames: ['Schorl']),
      _stone('Verre libyque'),
    ];
    List<String> found(String query) {
      final search = searchByName(stones, query);
      expect(search.approximate, search.stones.isNotEmpty, reason: query);
      return _titles(search.stones);
    }

    test('une lettre changée, oubliée, en trop ou échangée', () {
      for (final typed in [
        'amethiste',
        'améthyse',
        'amethystte',
        'amehtyste',
        'ametiste',
        // Pas fini d'être tapé.
        'amethis',
      ]) {
        expect(found(typed), ['Améthyste'], reason: typed);
      }
      expect(found('oeil de tygre'), ['Œil-de-tigre']);
      expect(found('oeil du tigre'), ['Œil-de-tigre']);
      expect(found('lapislazulli'), ['Lapis-lazuli']);
    });

    test('un nom écrit comme on l’entend', () {
      expect(found('malakite'), ['Malachite']);
      expect(found('safir'), ['Saphir']);
      expect(found('onix'), ['Onyx']);
    });

    test('un autre nom aussi', () {
      expect(found('shorl'), ['Tourmaline noire']);
      expect(otherNameFound(stones[7], 'shorl'), 'Schorl');
    });

    test('un nom trop différent ne donne rien', () {
      for (final typed in ['zzz', 'vert', 'rubis', 'pierre inventée', 'k']) {
        expect(found(typed), isEmpty, reason: typed);
      }
    });

    test('rien d’approchant quand un nom correspond', () {
      final search = searchByName(stones, 'amét');
      expect(search.approximate, isFalse);
      expect(_titles(search.stones), ['Améthyste', 'Amétrine']);
    });
  });

  test('un autre nom trouve la pierre, après les titres', () {
    final stones = [
      _stone('Barytine', otherNames: ['Baryte', 'Spath pesant']),
      _stone('Calcite', otherNames: ['Spath d’Islande']),
      _stone('Spathose'),
    ];
    expect(_titles(searchByName(stones, 'islande spath').stones), ['Calcite']);
    expect(_titles(searchByName(stones, 'spath').stones), [
      'Spathose',
      'Barytine',
      'Calcite',
    ]);
    // Un mot de chaque nom : ce n'est le nom de rien.
    expect(searchByName(stones, 'baryte pesant').stones, isEmpty);
    expect(_titles(suggestByName(stones, 'spath')), [
      'Spathose',
      'Barytine',
      'Calcite',
    ]);
    expect(
      _titles(suggestByName(stones, 'spath', where: (s) => s != stones[0])),
      ['Spathose', 'Calcite'],
    );
    expect(otherNameFound(stones[0], 'spath'), 'Spath pesant');
    expect(otherNameFound(stones[0], 'baryt'), isNull);
    expect(otherNameFound(stones[0], ''), isNull);
    // Choisie, la pierre remplit le champ de son titre : rien à expliquer.
    expect(otherNameFound(stones[0], 'Barytine'), isNull);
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
