import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/firebase_correction_repository.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/fake_firestore.dart';
import '../support/sample_catalog.dart';
import '../support/sample_corrections.dart';
import '../support/sample_feelings.dart';

void main() {
  late FlakyCorrections corrections;

  void setUpWith(CorrectionRepository real) {
    useMemoryStore();
    corrections = FlakyCorrections(real);
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(sampleFeelings),
      ),
      correctionRepository: corrections,
    );
  }

  setUp(
    () => setUpWith(
      SampleCorrectionRepository(bundle: FakeBundle(sampleCorrections)),
    ),
  );
  tearDown(() => locator.reset());

  /// Ouvre le résumé d'une fiche. Haute : tout y tient sans défiler.
  Future<void> open(
    WidgetTester tester,
    String stoneId, [
    Size size = const Size(400, 2400),
  ]) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: StoneView(uuidStone: stoneId),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Résumé'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  final publish = find.widgetWithText(FilledButton, 'Publier');
  bool canPublish(WidgetTester tester) =>
      tester.widget<FilledButton>(publish).onPressed != null;

  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.enterText(find.widgetWithText(TextField, label), text);
    await tester.pumpAndSettle();
  }

  const value = 'Ce qu’il faudrait lire';
  const source = 'Source : l’adresse de la page';

  testWidgets('proposer une correction, la retrouver, la supprimer', (
    tester,
  ) async {
    await open(tester, 'quartz');
    expect(find.byType(CorrectionCard), findsNothing);
    await tap(tester, find.text('Proposer une correction'));
    expect(canPublish(tester), isFalse);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Dureté'));
    // On part de ce que dit la fiche.
    expect(find.widgetWithText(TextField, '7'), findsOneWidget);
    expect(find.text('C’est ce que dit déjà la fiche.'), findsOneWidget);
    await type(tester, value, '7 pile');
    // Changer de donnée garde ce qui est tapé.
    await tap(tester, find.widgetWithText(ChoiceChip, 'Couleurs'));
    await tap(tester, find.widgetWithText(ChoiceChip, 'Dureté'));
    expect(find.text('Donne la page qui le dit.'), findsOneWidget);
    await type(tester, source, 'https://boutique.example/quartz');
    expect(find.text('Pas la page d’un site accepté.'), findsOneWidget);
    await type(tester, source, 'fr.wikipedia.org/wiki/Quartz');
    expect(find.text('Choisis un pseudo.'), findsOneWidget);
    await type(tester, 'Pseudo', 'Essai');
    expect(canPublish(tester), isTrue);
    await type(tester, value, 'va sur www.example');
    expect(find.text('Pas de lien.'), findsOneWidget);
    expect(canPublish(tester), isFalse);
    await type(tester, value, '7 pile');

    corrections.working = false;
    await tap(tester, publish);
    expect(find.textContaining('Publication impossible'), findsOneWidget);
    expect(find.text('7 pile'), findsOneWidget);
    corrections.working = true;
    await tap(tester, publish);

    for (final reopened in [false, true]) {
      if (reopened) await open(tester, 'quartz');
      expect(find.byType(CorrectionCard), findsOneWidget);
      expect(find.textContaining('Essai (toi)'), findsOneWidget);
      expect(find.text('Source : fr.wikipedia.org'), findsOneWidget);
      expect(find.textContaining('J’approuve'), findsNothing);
      expect(find.byTooltip('Signaler cette correction'), findsNothing);
    }

    // La même donnée ne se corrige pas deux fois ; le pseudo est proposé.
    await tap(tester, find.text('Proposer une correction'));
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Dureté'))
          .onSelected,
      isNull,
    );
    expect(find.widgetWithText(TextField, 'Essai'), findsOneWidget);
    await tap(tester, find.byTooltip('Fermer'));

    await tap(tester, find.byTooltip('Supprimer ma correction'));
    await tap(tester, find.text('Garder'));
    expect(find.byType(CorrectionCard), findsOneWidget);
    await tap(tester, find.byTooltip('Supprimer ma correction'));
    await tap(tester, find.text('Supprimer'));
    expect(find.byType(CorrectionCard), findsNothing);
  });

  testWidgets('la troisième approbation montre la correction sur la fiche', (
    tester,
  ) async {
    await open(tester, 'ruby');
    expect(find.byType(CorrectionCard), findsNWidgets(2));
    // La donnée livrée reste, la correction approuvée vient dessous.
    expect(find.textContaining('Birmanie, Mozambique'), findsWidgets);
    expect(find.text('Selon la communauté (5 approbations)'), findsOneWidget);
    expect(find.textContaining('Encore 1 approbation pour'), findsOneWidget);
    await tap(tester, find.text('J’approuve (2)'));
    expect(find.text('Selon la communauté (3 approbations)'), findsOneWidget);
    // Changer d'onglet ne relit rien.
    await tap(tester, find.text('Sources'));
    await tap(tester, find.text('Résumé'));
    expect(corrections.reads, 1);
    await tap(tester, find.text('J’approuve (3)'));
    expect(find.text('Selon la communauté (3 approbations)'), findsNothing);

    corrections.working = false;
    await tap(tester, find.text('J’approuve (2)'));
    expect(find.textContaining('Approbation non enregistrée'), findsOneWidget);
    expect(find.text('J’approuve (2)'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));

    corrections.error = const GoneException();
    await tap(tester, find.text('J’approuve (2)'));
    expect(find.text('J’approuve (2)'), findsNothing);
    expect(find.textContaining('vient d’être supprimée'), findsOneWidget);
  });

  testWidgets('signaler une correction, après confirmation', (tester) async {
    await open(tester, 'ruby');
    final flag = find.byTooltip('Signaler cette correction').first;
    await tap(tester, flag);
    await tap(tester, find.text('Annuler'));
    expect(find.byType(CorrectionCard), findsNWidgets(2));
    await tap(tester, flag);
    await tap(tester, find.text('Signaler'));
    expect(find.text('Correction signalée, merci.'), findsOneWidget);
    await open(tester, 'ruby');
    expect(find.byType(CorrectionCard), findsOneWidget);
  });

  testWidgets('corrections illisibles : les données restent, on réessaye', (
    tester,
  ) async {
    corrections.working = false;
    await open(tester, 'ruby');
    expect(find.text('Oxydes'), findsOneWidget);
    expect(find.text('Corrections indisponibles.'), findsOneWidget);
    corrections.working = true;
    await tap(tester, find.text('Réessayer'));
    expect(find.byType(CorrectionCard), findsNWidgets(2));
  });

  testWidgets('longs textes et formulaire tiennent sur un petit écran', (
    tester,
  ) async {
    await corrections.propose(
      stoneId: 'quartz',
      field: StoneField.hardness,
      value: 'mot' * 160,
      source: 'https://www.handbookofmineralogy.org/${'a' * 200}',
      author: 'W' * Feeling.maxAuthorLength,
    );
    const small = Size(320, 480);
    await open(tester, 'quartz', small);
    final list = find.descendant(
      of: find.byType(OverviewStoneWidget),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Proposer une correction'),
      100,
      scrollable: list.first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tap(tester, find.text('Proposer une correction'));
    await tester.scrollUntilVisible(
      find.text('Publier'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('en ligne : visible par tous, masquée si signalée', (
    tester,
  ) async {
    await locator.reset();
    final firestore = MemoryFirestore();
    final auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'ana', isAnonymous: true),
    );
    setUpWith(
      FirebaseCorrectionRepository(
        OnlineConnection(() async => (firestore: firestore, auth: auth)),
      ),
    );
    await open(tester, 'quartz');
    expect(find.textContaining('approbations inventés'), findsNothing);
    await tap(tester, find.text('Proposer une correction'));
    expect(find.textContaining('Visible par tout le monde'), findsOneWidget);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Dureté'));
    await type(tester, value, '7 pile');
    await type(tester, source, 'https://fr.wikipedia.org/wiki/Quartz');
    await type(tester, 'Pseudo', 'Essai');
    await tap(tester, publish);
    expect(find.textContaining('Essai (toi)'), findsOneWidget);

    final found = await firestore.collection('stones/quartz/corrections').get();
    await found.docs.single.reference.update({'reports': 3, 'hidden': true});
    await open(tester, 'quartz');
    expect(find.textContaining('Masquée après 3 signalements'), findsOneWidget);
    expect(find.byTooltip('Supprimer ma correction'), findsOneWidget);
  });
}
