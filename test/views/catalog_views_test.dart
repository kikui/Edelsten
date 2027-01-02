import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/routes/app_router.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';

/// Les textes du vrai catalogue tiennent-ils dans les écrans ?
void main() {
  setUp(() {
    useMemoryStore();
    setupLocator();
  });
  tearDown(() => locator.reset());

  testWidgets('chaque fiche livrée tient sur un petit téléphone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final stones = (await tester.runAsync(
      () => locator<StoneRepository>().getAllStones(),
    ))!;
    for (final stone in stones) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(stone.id),
          // Sans lui, MaterialApp ne construit aucun navigateur.
          onGenerateRoute: AppRouter.generateRoute,
          onGenerateInitialRoutes: (_) => [
            AppRouter.generateRoute(
              RouteSettings(name: RoutesNames.stone(stone.id)),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      for (final tab in [
        'Ressentis',
        'Résumé',
        'Histoires',
        'Photos',
        'Sources',
      ]) {
        // Les fichiers de test lancés ensemble partagent un fil : sans cette pause,
        // ce tour du catalogue bloque les autres au-delà de leur délai.
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${stone.id} : $tab');
      }
    }
  });
}
