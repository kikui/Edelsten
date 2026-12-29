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
    expect(model.visibleStones.single.title, 'Rubis');
    model.filter.text = '';
    expect(model.visibleStones, hasLength(all));
    model.filter.text = 'zzz';
    expect(model.visibleStones, isEmpty);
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
