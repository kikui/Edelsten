import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/firebase_feeling_repository.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/home/home.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/fake_firestore.dart';
import '../support/sample_catalog.dart';

void main() {
  tearDown(() => locator.reset());

  testWidgets('en ligne, la fiche dit que tout le monde lit mon ressenti', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    useMemoryStore();
    final firestore = MemoryFirestore();
    final auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'ana', isAnonymous: true),
    );
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: FirebaseFeelingRepository(
        OnlineConnection(() async => (firestore: firestore, auth: auth)),
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(home: StoneView(uuidStone: 'quartz')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('ressentis inventés'), findsNothing);
    expect(find.textContaining('pas des conseils de santé'), findsOneWidget);

    await tester.tap(find.text('Dire mon ressenti'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Visible par tout le monde'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Calme'));
    await tester.enterText(find.byType(TextField).last, 'Essai');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Publier'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Essai (toi)'), findsOneWidget);
    expect(firestore.dump(), contains('"calme"'));

    // Masqué par les signalements : son auteur l'apprend, et peut le supprimer.
    final feeling = (await firestore.collection('stones/quartz/feelings').get())
        .docs
        .single;
    await feeling.reference.update({'reports': 3, 'hidden': true});
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: const StoneView(uuidStone: 'quartz'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Masqué après 3 signalements'), findsOneWidget);
    expect(find.byTooltip('Supprimer mon ressenti'), findsOneWidget);
  });

  testWidgets(
    'en ligne, chercher par chakra compte les personnes et leurs votes',
    (tester) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      useMemoryStore();
      final firestore = MemoryFirestore();
      FirebaseFeelingRepository appOf(String uid) {
        final auth = MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: uid, isAnonymous: true),
        );
        return FirebaseFeelingRepository(
          OnlineConnection(() async => (firestore: firestore, auth: auth)),
        );
      }

      final ana = appOf('ana');
      for (final (stoneId, chakras) in [
        ('quartz', {Chakra.gorge}),
        ('amethyst', {Chakra.gorge, Chakra.coeur}),
        ('ruby', <Chakra>{}),
      ]) {
        await ana.publish(
          stoneId: stoneId,
          author: 'Essai',
          words: {FeelingWord.calme},
          chakras: chakras,
        );
      }
      final bob = appOf('bob');
      await bob.setVote((await bob.getFeelings('quartz')).single, voted: true);

      setupLocator(
        stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
        feelingRepository: appOf('lecteur'),
      );
      await tester.pumpWidget(const MaterialApp(home: FeelingSearchView()));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Gorge'));
      await tester.pumpAndSettle();
      expect(find.text('2 pierres pour le chakra « Gorge »'), findsOneWidget);
      // Le vote de Bob met le quartz devant, malgré l'ordre des noms.
      final cards = tester.widgetList<StoneChakraCard>(
        find.byType(StoneChakraCard),
      );
      expect(
        [for (final card in cards) card.result.stone.id],
        ['quartz', 'amethyst'],
      );
      expect(find.text('Cité par 2 personnes'), findsOneWidget);
      expect(find.text('Cité par 1 personne'), findsOneWidget);
      expect(find.textContaining('ressentis inventés'), findsNothing);
    },
  );

  for (final (route, page) in [
    (RoutesNames.stone('quartz'), StoneView),
    (RoutesNames.feelings, FeelingSearchView),
  ]) {
    testWidgets('$route ouverte par son adresse : une lecture des tendances, '
        'accueil compris', (tester) async {
      useMemoryStore();
      final connection = CountingConnection(
        () async => (firestore: MemoryFirestore(), auth: MockFirebaseAuth()),
      );
      setupLocator(
        stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
        feelingRepository: FirebaseFeelingRepository(connection),
      );
      tester.platformDispatcher.defaultRouteNameTestValue = route;
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();
      expect(find.byType(page), findsOneWidget);
      expect(find.byType(HomeView, skipOffstage: false), findsOneWidget);
      expect(connection.trendsRead, 1);
    });
  }
}
