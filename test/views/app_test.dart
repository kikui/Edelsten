import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/app_router.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';

void main() {
  final opened = <Uri>[];
  var canOpen = true;

  setUp(() {
    opened.clear();
    canOpen = true;
    useMemoryStore();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      correctionRepository: SampleCorrectionRepository(
        bundle: FakeBundle('[]'),
      ),
      linkOpener: (url) async {
        opened.add(url);
        return canOpen;
      },
    );
  });
  tearDown(() => locator.reset());

  Future<void> openStones(WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Ouvrir le grimoire'));
    await tester.pumpAndSettle();
  }

  void useSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('liste, recherche et fiche', (tester) async {
    useSize(tester, const Size(400, 900));
    await openStones(tester);
    expect(find.text('Améthyste'), findsOneWidget);

    await tester.tap(find.text('Chercher une pierre'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'rubi');
    await tester.pumpAndSettle();
    expect(find.byType(StoneListItem), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zircon');
    await tester.pumpAndSettle();
    expect(find.text('Aucune pierre à ce nom.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'rubis');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(StoneListItem, 'Rubis'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Résumé'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Birmanie, Mozambique'), findsOneWidget);
    expect(find.text('Al2O3'), findsOneWidget);
    await tester.tap(find.text('Histoires'));
    await tester.pumpAndSettle();
    expect(find.text('Le premier laser - 1960 [1]'), findsOneWidget);
    await tester.tap(find.text('Photos'));
    await tester.pumpAndSettle();
    expect(find.byType(PicturesStoneWidget), findsOneWidget);

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Fermer la recherche'));
    await tester.pumpAndSettle();
    expect(find.text('Améthyste'), findsOneWidget);
  });

  testWidgets('chaque donnée renvoie à une source qu\'on peut ouvrir', (
    tester,
  ) async {
    useSize(tester, const Size(400, 1400));
    await openStones(tester);
    await tester.tap(find.widgetWithText(StoneListItem, 'Rubis'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Résumé'));
    await tester.pumpAndSettle();
    expect(find.text('Dureté [1]'), findsOneWidget);
    expect(find.text('Famille [1]'), findsOneWidget);

    await tester.tap(find.text('Sources'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('[1] Page d’exemple'));
    await tester.tap(find.text('Auteur d’exemple, CC0'));
    expect(opened.map((url) => url.path), ['/ruby', '/photo/ruby']);

    canOpen = false;
    await tester.tap(find.text('[1] Page d’exemple'));
    await tester.pumpAndSettle();
    expect(find.textContaining("Impossible d'ouvrir"), findsOneWidget);
  });

  testWidgets('une suggestion complète le nom', (tester) async {
    useSize(tester, const Size(400, 900));
    await openStones(tester);
    await tester.tap(find.text('Chercher une pierre'));
    await tester.pumpAndSettle();
    final suggestion = find.descendant(
      of: find.byType(ListView),
      matching: find.widgetWithText(InkWell, 'Émeraude'),
    );
    await tester.enterText(find.byType(TextField), 'eme');
    await tester.pumpAndSettle();
    await tester.tap(suggestion);
    await tester.pumpAndSettle();
    expect(suggestion, findsNothing);
    expect(find.widgetWithText(TextField, 'Émeraude'), findsOneWidget);
    expect(find.byType(StoneListItem), findsOneWidget);

    // Au clavier, Entrée prend la première suggestion.
    await tester.enterText(find.byType(TextField), 'obs');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Obsidienne'), findsOneWidget);
  });

  testWidgets('une faute de frappe montre les noms proches', (tester) async {
    useSize(tester, const Size(400, 900));
    await openStones(tester);
    await tester.tap(find.text('Chercher une pierre'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'amethys');
    await tester.pumpAndSettle();
    expect(find.textContaining('Noms proches'), findsNothing);
    await tester.enterText(find.byType(TextField), 'amethiste');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(StoneListItem, 'Améthyste'), findsOneWidget);
    expect(find.byType(StoneListItem), findsOneWidget);
    expect(find.text('Aucune pierre à ce nom. Noms proches :'), findsOneWidget);
    // Peut-être pas une faute, mais une pierre absente.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demander cette pierre'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'amethiste'), findsOneWidget);
  });

  testWidgets('un autre nom trouve la pierre, et se lit partout', (
    tester,
  ) async {
    useSize(tester, const Size(400, 900));
    await openStones(tester);
    await tester.tap(find.text('Chercher une pierre'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'corindon');
    await tester.pumpAndSettle();
    expect(find.text('Corindon rouge'), findsOneWidget);
    expect(find.textContaining('Noms proches'), findsNothing);
    await tester.tap(find.text('Rubis (Corindon rouge)'));
    await tester.pumpAndSettle();
    // Le champ prend le titre : plus rien à expliquer sur la carte.
    expect(find.widgetWithText(TextField, 'Rubis'), findsOneWidget);
    expect(find.text('Corindon rouge'), findsNothing);
    await tester.tap(find.byType(StoneListItem));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Résumé'));
    await tester.pumpAndSettle();
    expect(find.text('Corindon rouge'), findsOneWidget);
    expect(find.textContaining('Autre nom'), findsOneWidget);
  });

  testWidgets('filtres : choisir, combiner au nom, retirer', (tester) async {
    useSize(tester, const Size(400, 900));
    await openStones(tester);
    await tester.tap(find.byTooltip('Trier et filtrer'));
    await tester.pumpAndSettle();
    // Aucune pierre du catalogue n'est rose : le choix n'est pas proposé.
    expect(find.widgetWithText(FilterChip, 'Rose'), findsNothing);
    await tester.tap(find.widgetWithText(FilterChip, 'Violet'));
    await tester.tap(find.widgetWithText(FilterChip, 'Rouge'));
    await tester.pumpAndSettle();
    expect(find.text('Voir 2 pierres'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Oxydes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voir 1 pierre'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(StoneListItem, 'Rubis'), findsOneWidget);
    expect(find.byType(StoneListItem), findsOneWidget);

    await tester.tap(find.text('Chercher une pierre'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'quartz');
    await tester.pumpAndSettle();
    expect(find.text('Aucune pierre ne correspond.'), findsOneWidget);
    await tester.tap(find.byTooltip('Fermer la recherche'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(InputChip, 'Oxydes'));
    await tester.pumpAndSettle();
    expect(find.byType(StoneListItem), findsNWidgets(2));
    await tester.tap(find.byTooltip('Trier et filtrer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Effacer les filtres'));
    await tester.pumpAndSettle();
    expect(find.text('Voir 5 pierres'), findsOneWidget);
    expect(find.byType(InputChip), findsNothing);
  });

  testWidgets('les filtres tiennent sur un petit téléphone', (tester) async {
    useSize(tester, const Size(320, 480));
    await openStones(tester);
    await tester.tap(find.byTooltip('Trier et filtrer'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Voir 5 pierres').hitTestable(), findsOneWidget);
  });

  testWidgets('favoris depuis la fiche, la liste et leur page', (tester) async {
    useSize(tester, const Size(400, 900));
    await openStones(tester);
    expect(find.byTooltip('Retirer des favoris'), findsNothing);

    await tester.tap(find.widgetWithText(StoneListItem, 'Améthyste'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajouter aux favoris'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);

    await tester.tap(find.text('Favoris'));
    await tester.pumpAndSettle();
    expect(find.byType(StoneListItem), findsOneWidget);
    await tester.tap(find.byTooltip('Retirer des favoris'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pierres'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favoris'));
    await tester.pumpAndSettle();
    expect(find.text('Aucune pierre en favori.'), findsOneWidget);
  });

  testWidgets("tous les écrans d'entrée tiennent sur un petit téléphone", (
    tester,
  ) async {
    useSize(tester, const Size(320, 480));
    for (final route in [
      RoutesNames.home,
      RoutesNames.stones,
      RoutesNames.favoritesStones,
      RoutesNames.notes,
      RoutesNames.stone('ruby'),
      RoutesNames.stone('inconnue'),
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

  testWidgets('lire plus bas agrandit le panneau, tirer du haut le réduit', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SlidingPanel(
          minHeight: 200,
          maxHeight: 400,
          header: const SizedBox(height: 40),
          panel: ListView(
            key: const Key('panneau'),
            children: [
              for (var line = 1; line <= 40; line++)
                SizedBox(height: 50, child: Text('Ligne $line')),
            ],
          ),
          body: const SizedBox.expand(),
        ),
      ),
    );
    final panel = find.byKey(const Key('panneau'));
    double height() => tester.getSize(panel).height;
    final closed = height();
    // La molette ne change rien.
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(tester.getCenter(panel)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 100)));
    await tester.pumpAndSettle();
    expect(height(), closed);
    await tester.drag(panel, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(height(), closed + 200);
    // Revenir en haut ne le réduit pas, tirer encore si.
    await tester.drag(panel, const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(find.text('Ligne 1'), findsOneWidget);
    expect(height(), closed + 200);
    await tester.drag(panel, const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(height(), closed);
  });

  testWidgets('la liste tient sur un petit téléphone en gros texte', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    useSize(tester, const Size(320, 568));
    await openStones(tester);
    expect(find.byType(StoneListItem), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
