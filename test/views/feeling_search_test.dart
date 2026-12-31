import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

void main() {
  late FlakyFeelings feelings;

  setUp(() {
    useMemoryStore();
    feelings = FlakyFeelings(
      SampleFeelingRepository(bundle: FakeBundle(sampleChakras)),
    );
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
    );
  });
  tearDown(() => locator.reset());

  Future<void> open(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chercher par ressenti'));
    await tester.pumpAndSettle();
  }

  Finder chip(String word) => find.widgetWithText(ChoiceChip, word);

  testWidgets('de l\'accueil à un mot, à la fiche, et retour avec mon vote', (
    tester,
  ) async {
    await open(tester, const Size(400, 900));
    expect(find.text('Que veux-tu ressentir ?'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(21));
    expect(find.byType(StoneTrendCard), findsNothing);

    await tester.tap(chip('Courage'));
    await tester.pumpAndSettle();
    expect(find.text('1 pierre pour « Courage »'), findsOneWidget);
    expect(find.text('8 personnes sur 10'), findsOneWidget);

    await tester.tap(find.text('Rubis'));
    await tester.pumpAndSettle();
    // La carte peut commencer juste sous le bas de l'écran ; la fiche est la
    // dernière page, l'accueil gardé dessous ayant le même bouton.
    await tester.ensureVisible(
      find.text('Pareil pour moi (7)', skipOffstage: false).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('9 personnes sur 11'), findsOneWidget);

    await tester.tap(chip('Sommeil'));
    await tester.pumpAndSettle();
    expect(
      find.text('Personne n’a encore choisi « Sommeil ».'),
      findsOneWidget,
    );
    expect(find.byType(StoneTrendCard), findsNothing);
  });

  testWidgets('par chakra, sans « sur 10 », jusqu\'à la fiche et retour', (
    tester,
  ) async {
    await open(tester, const Size(400, 900));
    await tester.tap(chip('Joie'));
    await tester.pumpAndSettle();
    await tester.tap(chip('Cœur'));
    await tester.pumpAndSettle();
    expect(find.text('1 pierre pour le chakra « Cœur »'), findsOneWidget);
    expect(find.text('Cité par 8 personnes').hitTestable(), findsOneWidget);
    // Le mot n'est plus choisi, et les autres n'ont pas dit non.
    expect(find.byType(StoneTrendCard), findsNothing);
    expect(find.textContaining('sur 10'), findsNothing);
    expect(tester.widget<ChoiceChip>(chip('Joie')).selected, isFalse);
    expect(tester.widget<ChoiceChip>(chip('Cœur')).selected, isTrue);

    await tester.tap(find.text('Rubis'));
    await tester.pumpAndSettle();
    // La carte peut commencer juste sous le bas de l'écran ; la fiche est la
    // dernière page, l'accueil gardé dessous ayant le même bouton.
    await tester.ensureVisible(
      find.text('Pareil pour moi (7)', skipOffstage: false).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Cité par 9 personnes'), findsOneWidget);

    await tester.tap(chip('Gorge'));
    await tester.pumpAndSettle();
    expect(
      find.text('Personne n’a encore cité le chakra « Gorge ».'),
      findsOneWidget,
    );
    expect(find.byType(StoneChakraCard), findsNothing);
  });

  testWidgets('en panne, on peut réessayer', (tester) async {
    feelings.working = false;
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chercher par ressenti'));
    await tester.pumpAndSettle();
    expect(find.text('Ressentis indisponibles.'), findsOneWidget);
    feelings.working = true;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.byType(ChoiceChip), findsNWidgets(21));
  });

  testWidgets('petit téléphone et gros texte', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Chercher par ressenti'), 100);
    await tester.ensureVisible(find.text('Chercher par ressenti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chercher par ressenti'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(chip('Courage'));
    await tester.pumpAndSettle();
    expect(find.byType(StoneTrendCard).hitTestable(), findsNothing);
    await tester.tap(chip('Courage'));
    await tester.pumpAndSettle();
    // La réponse arrive à l'écran sans avoir à défiler.
    expect(find.text('8 personnes sur 10').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
