import 'dart:convert';

import 'package:edelsten/core/repositories/quote_repository.dart';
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
  late FakeBundle quotes;
  late DateTime now;
  final opened = <Uri>[];

  void setUpWith(String json) {
    useMemoryStore();
    feelings = FlakyFeelings(SampleFeelingRepository(bundle: FakeBundle(json)));
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
      quoteRepository: QuoteRepository(bundle: quotes, now: () => now),
      linkOpener: (url) async {
        opened.add(url);
        return true;
      },
    );
  }

  setUp(() {
    quotes = FakeBundle(sampleQuotes(['Un', 'Deux']));
    now = DateTime(2026, 1, 1, 22);
    opened.clear();
  });
  tearDown(() => locator.reset());

  Future<void> start(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
  }

  testWidgets('de la tendance à la fiche, et retour avec mon vote', (
    tester,
  ) async {
    setUpWith(sampleFeelings);
    await start(tester, const Size(400, 1100));
    expect(find.textContaining('ressentis inventés'), findsOneWidget);
    expect(find.byType(StoneTrendCard), findsOneWidget);
    expect(find.text('8 personnes sur 10'), findsOneWidget);

    await tester.tap(find.text('Rubis'));
    await tester.pumpAndSettle();
    expect(find.text('Les plus partagés'), findsOneWidget);
    expect(find.byType(TrendBar), findsNWidgets(3));
    expect(find.text('2 personnes sur 10'), findsOneWidget);
    await tester.tap(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    expect(find.text('9 personnes sur 11'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('9 personnes sur 11'), findsOneWidget);
  });

  testWidgets('en panne : le grimoire reste ouvert, on peut réessayer', (
    tester,
  ) async {
    setUpWith(sampleFeelings);
    feelings.working = false;
    await start(tester, const Size(400, 900));
    expect(find.text('Tendances indisponibles.'), findsOneWidget);
    expect(find.text('Ouvrir le grimoire').hitTestable(), findsOneWidget);
    feelings.working = true;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.byType(StoneTrendCard), findsOneWidget);
  });

  testWidgets('sans aucun ressenti, l\'accueil invite à commencer', (
    tester,
  ) async {
    setUpWith('{}');
    await start(tester, const Size(400, 900));
    expect(find.textContaining('Pas encore de tendance'), findsOneWidget);
  });

  testWidgets('la phrase du jour ouvre sa source et change avec le jour', (
    tester,
  ) async {
    setUpWith(sampleFeelings);
    await start(tester, const Size(400, 1100));
    expect(find.text('« Un »'), findsOneWidget);
    await tester.tap(find.text('Auteur de Un, Œuvre'));
    expect(opened.single, Uri.parse('https://example.org/Un'));

    // L'appli restée ouverte la nuit, puis reprise le lendemain.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    now = DateTime(2026, 1, 2, 7);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('« Deux »'), findsOneWidget);
    expect(find.text('« Un »'), findsNothing);
  });

  testWidgets('sans phrase lisible, les tendances restent, et l\'inverse', (
    tester,
  ) async {
    quotes.json = null;
    setUpWith(sampleFeelings);
    await start(tester, const Size(400, 1100));
    expect(find.byType(StoneTrendCard), findsOneWidget);
    expect(find.text('La phrase du jour'), findsNothing);

    quotes.json = sampleQuotes(['Un']);
    feelings.working = false;
    await tester.pumpWidget(const SizedBox());
    await start(tester, const Size(400, 1100));
    expect(find.text('Tendances indisponibles.'), findsOneWidget);
    expect(find.text('« Un »'), findsOneWidget);
  });

  testWidgets('petit téléphone, gros texte, grands nombres', (tester) async {
    setUpWith(
      jsonEncode({
        'amethyst': [
          {
            'author': 'Essai',
            'words': ['concentration'],
            'date': '2026-01-01',
            'votes': 123456,
          },
        ],
      }),
    );
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester, const Size(320, 480));
    expect(tester.takeException(), isNull);
    expect(find.text('Ouvrir le grimoire').hitTestable(), findsOneWidget);
    await tester.scrollUntilVisible(find.byType(StoneTrendCard), 100);
    expect(tester.takeException(), isNull);
  });
}
