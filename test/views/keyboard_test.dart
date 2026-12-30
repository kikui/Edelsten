import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/note/note.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/keyboard.dart';
import '../support/sample_catalog.dart';
import '../support/sample_corrections.dart';
import '../support/sample_feelings.dart';

/// L'appli sans souris. Que chaque écran se parcoure en entier avec Tab est
/// contrôlé par `readability_test.dart`, qui les ouvre tous.
void main() {
  const tab = LogicalKeyboardKey.tab;
  const enter = LogicalKeyboardKey.enter;
  const escape = LogicalKeyboardKey.escape;

  setUp(() {
    useMemoryStore();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(sampleFeelings),
      ),
      correctionRepository: SampleCorrectionRepository(
        bundle: FakeBundle(sampleCorrections),
      ),
      noteRepository: FlakyNotes(),
    );
  });
  tearDown(() => locator.reset());

  Future<void> start(WidgetTester tester, [String? route]) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    if (route == null) return;
    tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(route);
    await tester.pumpAndSettle();
  }

  testWidgets('le contour suit le clavier et s\'efface à la souris', (
    tester,
  ) async {
    await start(tester);
    expect(ring(tester), isNull);
    await press(tester, tab);
    final search = find.widgetWithText(OutlinedButton, 'Chercher par ressenti');
    expect(isChosen(search), isTrue);
    expect(ring(tester)!.center, tester.getCenter(search));

    await tester.tap(find.text('Ce que les pierres nous font ressentir'));
    await tester.pumpAndSettle();
    expect(ring(tester), isNull);
    await press(tester, tab);
    expect(isChosen(find.widgetWithText(TextButton, 'Mes ressentis')), isTrue);
    expect(ring(tester), isNotNull);
  });

  testWidgets('le contour entoure un champ entier', (tester) async {
    await start(tester, RoutesNames.notes);
    await tabTo(
      tester,
      find.widgetWithText(FloatingActionButton, 'Nouvelle note'),
    );
    await press(tester, enter);
    expect(find.byType(NoteFormView), findsOneWidget);
    await tabTo(tester, find.byType(TextField));
    expect(
      ring(tester)!.height,
      greaterThan(tester.getSize(find.byType(EditableText)).height),
    );
  });

  testWidgets('dans le grimoire, les onglets viennent avant les pierres', (
    tester,
  ) async {
    await start(tester, RoutesNames.stones);
    await press(tester, tab);
    expect(isChosen(find.byType(BottomNavigationBar)), isTrue);
    await tabTo(tester, find.byType(StoneSearchBar));
    await tabTo(tester, find.byType(StoneListItem));
    expect(isChosen(find.byType(FavoryButton)), isFalse);
    await press(tester, tab);
    expect(isChosen(find.byType(FavoryButton)), isTrue);
    await press(tester, enter);
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);
  });

  testWidgets('chercher une pierre et l\'ouvrir', (tester) async {
    await start(tester, RoutesNames.stones);
    final searchButton = find.byTooltip('Rechercher');
    await tabTo(tester, searchButton);
    await press(tester, enter);
    expect(isChosen(find.byType(TextField)), isTrue);
    // Rien de tapé : Échap referme, et rend la main au bouton.
    await press(tester, escape);
    expect(find.byType(TextField), findsNothing);
    expect(isChosen(searchButton), isTrue);

    await press(tester, enter);
    await tester.enterText(find.byType(TextField), 'r');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'rub');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byType(StoneListItem), findsOneWidget);
    // La barre garde la main : Échap y referme la recherche.
    expect(isChosen(find.byType(StoneSearchBar)), isTrue);
    await press(tester, escape);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(StoneListItem), findsWidgets);
    await tabTo(tester, find.byType(StoneListItem));
    await press(tester, enter);
    expect(find.byType(StoneView), findsOneWidget);
  });

  testWidgets('le premier Échap ferme les propositions, pas la recherche', (
    tester,
  ) async {
    await start(tester, RoutesNames.stones);
    await tabTo(tester, find.byTooltip('Rechercher'));
    await press(tester, enter);
    await tester.enterText(find.byType(TextField), 'e');
    await tester.pumpAndSettle();
    await press(tester, escape);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.widgetWithText(TextField, 'e'), findsOneWidget);
    await press(tester, escape);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('Échap ferme les filtres et une question', (tester) async {
    await start(tester, RoutesNames.stones);
    await tabTo(tester, find.byTooltip('Trier et filtrer'));
    await press(tester, enter);
    expect(find.byType(StoneFiltersSheet), findsOneWidget);
    await tabTo(tester, find.byType(FilterChip));
    await press(tester, enter);
    await press(tester, escape);
    expect(find.byType(StoneFiltersSheet), findsNothing);
    // Retour là d'où l'on vient.
    expect(isChosen(find.byTooltip('Trier et filtrer')), isTrue);
    expect(find.byType(InputChip), findsOneWidget);
  });

  testWidgets('Échap ferme un formulaire, en demandant si on perd un texte', (
    tester,
  ) async {
    await start(tester, RoutesNames.stone('ruby'));
    final write = find.text('Dire mon ressenti');
    Future<void> open() async {
      await tabTo(tester, find.byType(FeelingsStoneWidget));
      await tabTo(
        tester,
        find.ancestor(of: write, matching: find.byType(FilledButton)),
      );
      await press(tester, enter);
      expect(find.byType(FeelingFormView), findsOneWidget);
    }

    // Vide : sans question.
    await open();
    await press(tester, escape);
    expect(find.byType(FeelingFormView), findsNothing);

    await open();
    await tabTo(tester, find.widgetWithText(FilterChip, 'Calme'));
    await press(tester, enter);
    await press(tester, escape);
    expect(find.text('Quitter sans publier\u00a0?'), findsOneWidget);
    // Échap encore : rester, rien n'est perdu.
    await press(tester, escape);
    expect(find.text('Quitter sans publier\u00a0?'), findsNothing);
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Calme'))
          .selected,
      isTrue,
    );
    await press(tester, escape);
    await tabTo(tester, find.widgetWithText(TextButton, 'Quitter'));
    await press(tester, enter);
    expect(find.byType(FeelingFormView), findsNothing);
    expect(find.byType(StoneView), findsOneWidget);
  });

  testWidgets('corriger une fiche : quitter avec un texte demande d\'abord', (
    tester,
  ) async {
    await start(tester, RoutesNames.stone('ruby'));
    await tabTo(tester, find.widgetWithText(Tab, 'Résumé'));
    await press(tester, enter);
    final propose = find.ancestor(
      of: find.text('Proposer une correction'),
      matching: find.bySubtype<ButtonStyleButton>(),
    );
    await tabTo(tester, propose);
    await press(tester, enter);
    expect(find.byType(CorrectionFormView), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Autre chose');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans publier\u00a0?'), findsOneWidget);
    await tester.tap(find.text('Rester'));
    await tester.pumpAndSettle();
    expect(find.text('Autre chose'), findsOneWidget);
  });

  testWidgets('Échap ne quitte pas une page ordinaire', (tester) async {
    await start(tester, RoutesNames.stone('ruby'));
    await press(tester, tab);
    await press(tester, escape);
    expect(find.byType(StoneView), findsOneWidget);
  });

  testWidgets('les touches font défiler une page sans rien y choisir', (
    tester,
  ) async {
    await start(tester, RoutesNames.about);
    final list = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(list.pixels, 60);
    await press(tester, LogicalKeyboardKey.pageDown);
    expect(list.pixels, closeTo(60 + list.viewportDimension * 0.8, 0.1));
    await press(tester, LogicalKeyboardKey.end);
    expect(list.pixels, list.maxScrollExtent);
    await press(tester, LogicalKeyboardKey.home);
    expect(list.pixels, 0);
  });

  testWidgets('dans un champ, les flèches restent au champ', (tester) async {
    await start(tester, RoutesNames.stone('ruby'));
    await tester.tap(find.text('Dire mon ressenti'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, 'Avec tes mots (facultatif)');
    await tabTo(tester, field);
    final list = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    final before = list.pixels;
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(list.pixels, before);
    expect(isChosen(field), isTrue);
  });
}
