import 'dart:convert';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => locator.reset());

  test('la recherche se resserre puis se rouvre', () async {
    useMemoryStore();
    setupLocator();
    final model = StonesModel();
    await model.loadStones();
    final all = model.stones.length;
    model.filter.text = 'rubi';
    // Le spinelle rouge : « Rubis balais ».
    expect(model.visibleStones.map((stone) => stone.title), [
      'Rubis',
      'Spinelle',
    ]);
    expect(model.otherNameFound(model.visibleStones.last), 'Rubis balais');
    expect(model.approximate, isFalse);
    model.filter.text = 'rubys';
    expect(model.visibleStones.first.title, 'Rubis');
    expect(model.approximate, isTrue);
    // Cachée par un filtre, elle n'est pas remplacée par une voisine.
    model.toggleFilter(model.filters.colors, StoneColor.vert);
    model.filter.text = 'rubis';
    expect(model.visibleStones.map((s) => s.title), isNot(contains('Rubis')));
    expect(model.approximate, isFalse);
    model.clearFilters();
    model.filter.text = '';
    expect(model.visibleStones, hasLength(all));
    model.filter.text = 'zzz';
    expect(model.visibleStones, isEmpty);
  });

  test('les pays proposés : ceux de l’écran, les plus fréquents', () async {
    useMemoryStore(favorites: ['a', 'c']);
    Map<String, Object> stone(String id, List<String> countries) => {
      'id': id,
      'title': id,
      'countries': countries,
    };
    setupLocator(
      stoneRepository: StoneRepository(
        bundle: FakeBundle(
          jsonEncode([
            // Deux fois le Royaume-Uni sur une pierre : une seule de comptée.
            stone('a', ['Écosse', 'Angleterre', 'Inde', 'Éthiopie']),
            stone('b', ['Inde', 'Zambie']),
            stone('c', ['Inde', 'Zambie', 'Brésil']),
          ]),
        ),
      ),
    );
    final model = StonesModel();
    await model.loadStones();
    expect(model.availableCountries, [
      'Brésil',
      'Éthiopie',
      'Inde',
      'Royaume-Uni',
      'Zambie',
    ]);
    expect(model.mainCountries(2), ['Inde', 'Zambie']);
    expect(model.mainCountries(3), ['Brésil', 'Inde', 'Zambie']);
    expect(model.mainCountries(9), model.availableCountries);

    final favorites = FavoritesModel();
    await favorites.loadStones();
    favorites.toggleFilter(favorites.filters.countries, 'Zambie');
    expect(favorites.visibleStones.single.id, 'c');
    favorites.toggleFilter(favorites.filters.countries, 'Royaume-Uni');
    expect(favorites.visibleStones, hasLength(2));
    favorites.clearFilters();
    expect(favorites.filters.count, 0);
  });

  test('un favori est enregistré, et retrouvé au lancement suivant', () async {
    useMemoryStore(favorites: ['emerald', 'disparue']);
    setupLocator();
    final model = StonesModel();
    await model.loadStones();
    expect(model.isFavory('emerald'), isTrue);
    await model.toggleFavory('ruby');
    await model.toggleFavory('emerald');

    await locator.reset();
    setupLocator();
    final favorites = FavoritesModel();
    await favorites.loadStones();
    expect(favorites.stones.map((stone) => stone.id), ['ruby']);
    final stone = StoneModel();
    await stone.getStone('ruby');
    expect(stone.isFavory, isTrue);
  });

  test('un écran fermé pendant le chargement ne casse rien', () async {
    useMemoryStore();
    setupLocator();
    final model = StoneModel();
    final loading = model.getStone('ruby');
    model.dispose();
    await loading;
  });

  test('catalogue illisible : la liste explique et ne plante pas', () async {
    useMemoryStore();
    setupLocator(stoneRepository: StoneRepository(bundle: FakeBundle(null)));
    final model = StonesModel();
    await model.loadStones();
    expect(model.state, ViewState.idle);
    expect(model.errorMessage, contains('indisponibles'));
  });

  test('un favori refusé par le stockage est annulé', () async {
    final users = FlakyUsers({'emerald'})..canWrite = false;
    setupLocator(userRepository: users);
    final model = StonesModel();
    await model.loadStones();
    await model.toggleFavory('ruby');
    await model.toggleFavory('emerald');
    expect(model.isFavory('ruby'), isFalse);
    expect(model.isFavory('emerald'), isTrue);
  });

  test('des favoris illisibles ne sont jamais écrasés', () async {
    final users = FlakyUsers({'emerald'})..canRead = false;
    setupLocator(userRepository: users);
    final model = StonesModel();
    await model.loadStones();
    expect(model.stones, isNotEmpty);
    await model.toggleFavory('ruby');
    expect(model.isFavory('ruby'), isFalse);
    final favorites = FavoritesModel();
    await favorites.loadStones();
    expect(favorites.errorMessage, isNotNull);

    users.canRead = true;
    await model.toggleFavory('ruby');
    expect(users.saved, {'emerald', 'ruby'});
  });
}
