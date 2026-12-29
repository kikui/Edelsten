import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_data.dart';

void main() {
  group('StoneRepository', () {
    test('lit les pierres une seule fois, champs manquants compris', () async {
      final bundle = FakeBundle('''
[{"id": "jade", "title": "Jadéite", "histories": [{"title": "Chine"}]},
 {"id": "opal", "title": "Opale", "countries": ["Australie"]}]''');
      final repository = StoneRepository(bundle: bundle);

      final stones = await repository.getAllStones();
      expect(stones.map((stone) => stone.title), ['Jadéite', 'Opale']);
      expect(stones.first.countries, isEmpty);
      expect(stones.first.histories.single.title, 'Chine');
      expect((await repository.getOneStone('opal'))!.countries, ['Australie']);
      expect(await repository.getOneStone('inconnue'), isNull);
      expect(bundle.reads, 1);
    });

    test('réessaie après une lecture ratée', () async {
      final bundle = FakeBundle(null);
      final repository = StoneRepository(bundle: bundle);
      await expectLater(repository.getAllStones(), throwsStateError);
      bundle.json = '[{"id": "opal", "title": "Opale"}]';
      expect(await repository.getAllStones(), hasLength(1));
    });
  });

  test('UserRepository garde les favoris sur l\'appareil', () async {
    useMemoryStore();
    expect(await UserRepository().getFavorites(), isEmpty);
    await UserRepository().saveFavorites({'ruby', 'quartz'});
    expect(await UserRepository().getFavorites(), {'ruby', 'quartz'});
    await UserRepository().saveFavorites({});
    expect(await UserRepository().getFavorites(), isEmpty);
  });
}
