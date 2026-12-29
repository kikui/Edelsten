import 'dart:convert';

import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/views/home/home.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

void main() {
  late FlakyFeelings feelings;

  void setUpWith(String json) {
    useMemoryStore();
    feelings = FlakyFeelings(SampleFeelingRepository(bundle: FakeBundle(json)));
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
    );
  }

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
    expect(find.byType(HomeTrendCard), findsOneWidget);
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
    expect(find.byType(HomeTrendCard), findsOneWidget);
  });

  testWidgets('sans aucun ressenti, l\'accueil invite à commencer', (
    tester,
  ) async {
    setUpWith('{}');
    await start(tester, const Size(400, 900));
    expect(find.textContaining('Pas encore de tendance'), findsOneWidget);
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
    await tester.scrollUntilVisible(find.byType(HomeTrendCard), 100);
    expect(tester.takeException(), isNull);
  });
}
