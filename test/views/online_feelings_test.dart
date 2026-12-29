import 'package:edelsten/core/repositories/firebase_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/views/stone/stone.dart';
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
    tester.view.physicalSize = const Size(400, 1100);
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
        connect: () async => (firestore: firestore, auth: auth),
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
  });
}
