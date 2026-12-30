import 'package:edelsten/core/licenses.dart';
import 'package:edelsten/core/repositories/firebase_feeling_repository.dart';
import 'package:edelsten/core/repositories/quote_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/app_router.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/about/about.dart';
import 'package:edelsten/views/home/home.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

void main() {
  final opened = <Uri>[];

  void setUpWith({bool online = false}) {
    useMemoryStore();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: online
          // La page ne doit rien lire en ligne : la connexion échouerait.
          ? FirebaseFeelingRepository(
              OnlineConnection(() => throw StateError('hors ligne')),
            )
          : SampleFeelingRepository(bundle: FakeBundle(sampleFeelings)),
      quoteRepository: QuoteRepository(bundle: FakeBundle(null)),
      linkOpener: (url) async {
        opened.add(url);
        return true;
      },
    );
  }

  setUp(opened.clear);
  tearDown(() => locator.reset());

  void setSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AboutView(),
        onGenerateRoute: AppRouter.generateRoute,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('de l\'accueil à la page, puis à « Mes ressentis », et retour', (
    tester,
  ) async {
    setUpWith();
    // Plus large qu'un téléphone : la police des tests l'est aussi.
    setSize(tester, const Size(480, 900));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    // Sur la même ligne : les tendances restent visibles sans défiler.
    expect(
      tester.getCenter(find.text('À propos')).dy,
      tester.getCenter(find.text('Mes ressentis')).dy,
    );
    await tester.tap(find.text('À propos'));
    await tester.pumpAndSettle();
    expect(find.byType(AboutView), findsOneWidget);

    final link = find.text('Ouvrir « Mes ressentis »');
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.byType(MyFeelingsView), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeView), findsOneWidget);
  });

  testWidgets('avec la communauté d\'exemple, rien n\'est dit publié', (
    tester,
  ) async {
    setUpWith();
    await open(tester);
    expect(find.textContaining('Rien pour l’instant'), findsOneWidget);
    expect(find.textContaining('Firebase'), findsNothing);
    expect(find.textContaining('Garde cet ordre'), findsNothing);
    expect(find.textContaining('après 3 signalements'), findsOneWidget);
    expect(find.textContaining('ceux de Wikimedia Commons'), findsOneWidget);
    expect(find.textContaining('à 3 approbations'), findsOneWidget);
  });

  testWidgets('en ligne, dit ce qui est public et ce qui reste après', (
    tester,
  ) async {
    setUpWith(online: true);
    await open(tester);
    expect(find.textContaining('Rien pour l’instant'), findsNothing);
    expect(find.textContaining('tout le monde les voit'), findsOneWidget);
    expect(find.textContaining('chez Firebase'), findsOneWidget);
    expect(find.textContaining('Garde cet ordre'), findsOneWidget);
    expect(find.textContaining('Restent en ligne'), findsOneWidget);
    expect(find.textContaining('ressentis inventés'), findsNothing);
  });

  testWidgets('ouvre chaque licence, et celles des logiciels', (tester) async {
    setUpWith();
    await open(tester);
    for (final name in licenseUrls.keys) {
      await tester.ensureVisible(find.text(name));
      await tester.tap(find.text(name));
    }
    expect(opened, licenseUrls.values.map(Uri.parse));

    final software = find.text('Logiciels utilisés et leurs licences');
    await tester.ensureVisible(software);
    await tester.tap(software);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LicensePage), findsOneWidget);
  });

  test('chaque licence du catalogue livré a son lien', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final stones = await StoneRepository().getAllStones();
    final used = {
      for (final stone in stones)
        for (final picture in stone.pictures) picture.license,
    };
    expect({...used}..remove('Domaine public'), licenseUrls.keys.toSet());
  });

  testWidgets('tient sur un petit téléphone, en gros texte', (tester) async {
    setUpWith(online: true);
    setSize(tester, const Size(320, 480));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.textContaining('conseils de santé'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('se recharge par son adresse', (tester) async {
    setUpWith();
    tester.platformDispatcher.defaultRouteNameTestValue = RoutesNames.about;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.byType(AboutView), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeView), findsOneWidget);
  });
}
