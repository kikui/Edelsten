import 'package:edelsten/core/services/authentication_service.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/app_router.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';

void main() {
  tearDown(() => locator.reset());

  Future<void> openStones(WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text("Continuer en tant qu'utilisateur"));
    await tester.pumpAndSettle();
  }

  void useSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets("sans Firebase, l'appli démarre et explique", (tester) async {
    setupLocator();
    await openStones(tester);
    expect(find.textContaining('Catalogue indisponible'), findsOneWidget);
  });

  testWidgets('liste, recherche et fiche, sans compte', (tester) async {
    useSize(tester, const Size(400, 900));
    await setupFakeLocator();
    await openStones(tester);
    expect(find.byType(StoneListItem), findsNWidgets(3));
    expect(find.byType(FavoryButton), findsNothing);

    await tester.tap(find.text('Chercher une pierre'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'rubi');
    await tester.pumpAndSettle();
    expect(find.byType(StoneListItem), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'rubix');
    await tester.pumpAndSettle();
    expect(find.text('Aucune pierre à ce nom.'), findsOneWidget);
    await tester.tap(find.byTooltip('Fermer la recherche'));
    await tester.pumpAndSettle();
    expect(find.byType(StoneListItem), findsNWidgets(3));

    await tester.tap(find.widgetWithText(StoneListItem, 'Rubis'));
    await tester.pumpAndSettle();
    expect(find.text('Birmanie, Mozambique'), findsOneWidget);
    expect(find.text('Al2O3'), findsOneWidget);
    await tester.tap(find.text('Histoires'));
    await tester.pumpAndSettle();
    expect(find.text('Couronnes - Moyen Âge'), findsOneWidget);
    await tester.tap(find.text('Photos'));
    await tester.pumpAndSettle();
    expect(find.byType(PicturesStoneWidget), findsOneWidget);

    await tester.tap(find.byTooltip('Commentaires'));
    await tester.pumpAndSettle();
    expect(find.text('Magnifique !'), findsOneWidget);
    expect(find.text('02/01/2020 03:04'), findsOneWidget);
    expect(find.byTooltip('Envoyer'), findsNothing);

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byType(StoneListItem), findsNWidgets(3));
  });

  testWidgets('connexion, favoris, commentaire, déconnexion', (tester) async {
    useSize(tester, const Size(400, 900));
    await setupFakeLocator();
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(find.text('Connexion échouée'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'a@example.com');
    await tester.enterText(find.byType(TextField).last, 'secret');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);

    await tester.tap(find.widgetWithText(StoneListItem, 'Rubis'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajouter aux favoris'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Commentaires'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Superbe pierre');
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    expect(find.text('Superbe pierre'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.thumb_up).first);
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retirer des favoris'), findsNWidgets(2));

    await tester.tap(find.text('Favoris'));
    await tester.pumpAndSettle();
    expect(find.byType(StoneListItem), findsNWidgets(2));

    await tester.tap(find.text('Paramètres'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Déconnexion'));
    await tester.pumpAndSettle();
    expect(find.text("S'inscrire"), findsOneWidget);
    expect(locator<AuthenticationService>().user, isNull);
  });

  testWidgets("tous les écrans d'entrée tiennent sur un petit téléphone", (
    tester,
  ) async {
    useSize(tester, const Size(320, 480));
    setupLocator();
    for (final route in [
      RoutesNames.home,
      RoutesNames.login,
      RoutesNames.register,
      RoutesNames.inComing,
      // Page rechargée sur le web : la pierre est perdue, retour à la liste.
      RoutesNames.stone,
      '/inconnue',
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(route),
          onGenerateInitialRoutes: (_) => [
            AppRouter.generateRoute(RouteSettings(name: route)),
          ],
          onGenerateRoute: AppRouter.generateRoute,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: route);
    }
    expect(find.textContaining('Page introuvable'), findsOneWidget);
  });

  testWidgets('la poignée agrandit puis réduit le panneau', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SlidingPanel(
          minHeight: 200,
          maxHeight: 400,
          header: SizedBox(height: 40, child: Text('Poignée')),
          panel: SizedBox.expand(key: Key('panneau')),
          body: SizedBox.expand(),
        ),
      ),
    );
    double height() => tester.getSize(find.byKey(const Key('panneau'))).height;
    final closed = height();
    await tester.drag(find.text('Poignée'), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(height(), closed + 200);
    await tester.drag(find.text('Poignée'), const Offset(0, 150));
    await tester.pumpAndSettle();
    expect(height(), closed);
  });
}
