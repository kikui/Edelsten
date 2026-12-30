import 'package:edelsten/core/repositories/firebase_correction_repository.dart';
import 'package:edelsten/core/repositories/firebase_feeling_repository.dart';
import 'package:edelsten/core/repositories/quote_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/fake_firestore.dart';
import '../support/sample_catalog.dart';

/// La communauté en ligne, sur un appareil qui perd puis retrouve le réseau.
void main() {
  late NetworkStatus network;
  late int connections;

  setUp(() {
    network = NetworkStatus();
    connections = 0;
    useMemoryStore(favorites: ['ruby']);
    final firestore = MemoryFirestore();
    final auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'ana', isAnonymous: true),
    );
    final online = OnlineConnection(() async {
      connections++;
      return (firestore: firestore, auth: auth);
    }, network: network);
    setupLocator(
      networkStatus: network,
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: FirebaseFeelingRepository(online),
      correctionRepository: FirebaseCorrectionRepository(online),
      quoteRepository: QuoteRepository(bundle: FakeBundle(null)),
    );
  });
  tearDown(() => locator.reset());

  Future<void> open(WidgetTester tester, [String? route]) async {
    tester.view.physicalSize = const Size(480, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    if (route != null) {
      tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
    }
    await tester.pumpAndSettle();
  }

  final offline = find.textContaining('tu es hors connexion');

  testWidgets('sans réseau, l\'accueil le dit, puis se relit au retour', (
    tester,
  ) async {
    network.value = true;
    await open(tester);
    expect(
      find.textContaining('Tendances indisponibles : tu es hors connexion.'),
      findsOneWidget,
    );
    expect(find.textContaining('s’ouvrent sans réseau'), findsOneWidget);
    expect(connections, 0);

    network.value = false;
    await tester.pumpAndSettle();
    expect(offline, findsNothing);
    expect(find.textContaining('Pas encore de tendance'), findsOneWidget);
  });

  testWidgets('sans réseau, la fiche et les favoris se lisent', (tester) async {
    network.value = true;
    await open(tester, RoutesNames.stone('ruby'));
    expect(
      find.textContaining('Ressentis indisponibles : tu es hors connexion.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Résumé'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Oxydes'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining('Corrections indisponibles : tu es hors connexion.'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(OverviewStoneWidget),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);
  });

  testWidgets('réseau perdu en écrivant : rien n\'est perdu, on dit pourquoi', (
    tester,
  ) async {
    await open(tester, RoutesNames.stone('quartz'));
    await tester.tap(find.text('Dire mon ressenti'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Calme'));
    await tester.enterText(find.byType(TextField).last, 'Essai');
    await tester.pumpAndSettle();
    final publish = find.widgetWithText(FilledButton, 'Publier');

    network.value = true;
    await tester.tap(publish);
    await tester.pumpAndSettle();
    expect(
      find.text('Publication impossible : tu es hors connexion.'),
      findsOneWidget,
    );
    expect(find.text('Essai'), findsOneWidget);

    network.value = false;
    await tester.tap(publish);
    await tester.pumpAndSettle();
    expect(find.textContaining('Essai (toi)'), findsOneWidget);
  });

  testWidgets('la communauté d\'exemple n\'accuse jamais le réseau', (
    tester,
  ) async {
    network.value = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            RetryMessage('Ressentis indisponibles.', onRetry: () {}),
            Text(failureText('Vote non enregistré', isSample: true)),
          ],
        ),
      ),
    );
    expect(offline, findsNothing);
    expect(find.text('Vote non enregistré, réessaye.'), findsOneWidget);
  });
}
