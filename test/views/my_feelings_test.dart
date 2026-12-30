import 'dart:async';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:edelsten/core/repositories/firebase_correction_repository.dart';
import 'package:edelsten/core/repositories/firebase_feeling_repository.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/sample_request_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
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

/// Une panne après [left] effacements ; [gate] les fait attendre.
class _Limited extends FlakyFeelings {
  _Limited(super.real);

  int left = 1000;
  Future<void>? gate;

  Future<void> _spend(Future<void> Function() action) async {
    await gate;
    if (left-- <= 0) throw StateError('en panne');
    await action();
  }

  @override
  Future<void> delete(Feeling feeling) => _spend(() => super.delete(feeling));

  @override
  Future<void> setVote(Feeling feeling, {required bool voted}) =>
      _spend(() => super.setVote(feeling, voted: voted));
}

void main() {
  late _Limited feelings;
  late FlakyCorrections corrections;

  setUp(() {
    useMemoryStore();
    feelings = _Limited(
      SampleFeelingRepository(bundle: FakeBundle(sampleFeelings)),
    );
    corrections = FlakyCorrections(
      SampleCorrectionRepository(bundle: FakeBundle(sampleCorrections)),
    );
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
      correctionRepository: corrections,
      requestRepository: SampleRequestRepository(bundle: FakeBundle('[]')),
    );
  });
  tearDown(() => locator.reset());

  /// Écrits sur le quartz et le rubis, et les deux du rubis votés.
  Future<void> fill() async {
    for (final stoneId in ['ruby', 'quartz']) {
      await feelings.publish(
        stoneId: stoneId,
        author: 'Essai',
        words: {FeelingWord.calme},
        text: 'Texte $stoneId',
      );
    }
    for (final feeling in await feelings.getFeelings('ruby')) {
      if (!feeling.mine) await feelings.setVote(feeling, voted: true);
    }
  }

  Future<Correction> propose(CorrectionRepository from, String stoneId) =>
      from.propose(
        stoneId: stoneId,
        field: StoneField.hardness,
        value: 'Dureté $stoneId',
        source: 'https://fr.wikipedia.org/wiki/Exemple',
        author: 'Essai',
      );

  /// Une proposée sur l'améthyste, et les deux du rubis approuvées.
  Future<void> fillCorrections() async {
    await propose(corrections, 'amethyst');
    for (final correction in await corrections.getCorrections('ruby')) {
      await corrections.setApproval(correction, approved: true);
    }
  }

  void useSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> open(WidgetTester tester, Size size) async {
    useSize(tester, size);
    await tester.pumpWidget(const MaterialApp(home: MyFeelingsView()));
    await tester.pumpAndSettle();
  }

  group('MyFeelingsModel', () {
    test('pierre par pierre, le mien d\'abord', () async {
      await fill();
      final model = MyFeelingsModel();
      await model.load();
      expect(model.stones.map((entry) => entry.stone.id), ['quartz', 'ruby']);
      expect(model.stones.last.feelings.map((f) => f.author), [
        'Essai',
        'Peu',
        'Beaucoup',
      ]);
      expect((model.written, model.voted), (2, 2));
    });

    test('un échec en route garde ce qui reste', () async {
      await fill();
      final model = MyFeelingsModel();
      await model.load();
      feelings.left = 2;
      expect(await model.removeAll(), isFalse);
      expect(model.clearing, isFalse);
      expect(model.written + model.voted, 2);
      expect(await feelings.getMine(), hasLength(2));
      feelings.left = 1000;
      expect(await model.removeAll(), isTrue);
      expect(model.stones, isEmpty);
      expect(await feelings.getMine(), isEmpty);
    });

    test('un effacement pendant une relecture ne revient pas', () async {
      await fill();
      final model = MyFeelingsModel();
      await model.load();
      final removed = model.stones.first.feelings.single;
      await Future.wait([model.refresh(), model.remove(removed)]);
      expect(model.stones.map((entry) => entry.stone.id), ['ruby']);
    });

    test('mes corrections et approbations, avec mes ressentis', () async {
      await fill();
      await fillCorrections();
      final model = MyFeelingsModel();
      await model.load();
      expect(model.stones.map((entry) => entry.stone.id), [
        'amethyst',
        'quartz',
        'ruby',
      ]);
      expect(model.stones.first.feelings, isEmpty);
      // De la plus récente à la plus ancienne.
      expect(model.stones.last.corrections.map((c) => c.author), [
        'Presque',
        'Approuvée',
      ]);
      expect((model.proposed, model.approved, model.total), (1, 2, 7));

      // La pierre part avec sa dernière ligne.
      final mine = model.stones.first.corrections.single;
      expect(await model.removeCorrection(mine), isTrue);
      expect(model.stones.first.stone.id, 'quartz');
      corrections.working = false;
      expect(await model.removeAll(), isFalse);
      // Sur le rubis, les ressentis partent avant les corrections.
      expect((model.written, model.voted, model.approved), (0, 0, 2));
      corrections.working = true;
      expect(await model.removeAll(), isTrue);
      expect(model.stones, isEmpty);
      expect(await corrections.getMine(), isEmpty);
    });

    test('l\'écran fermé, l\'effacement va au bout', () async {
      await fill();
      final model = MyFeelingsModel();
      await model.load();
      final all = model.removeAll();
      model.dispose();
      expect(await all, isTrue);
      expect(await feelings.getMine(), isEmpty);
    });
  });

  testWidgets('depuis l\'accueil : vide, puis rempli par une fiche', (
    tester,
  ) async {
    useSize(tester, const Size(400, 1100));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mes ressentis'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rien pour l’instant'), findsOneWidget);
    expect(find.text('Tout effacer'), findsNothing);

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rubis').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mes ressentis'));
    await tester.pumpAndSettle();
    expect(find.text('Elle me réveille.'), findsOneWidget);

    // Retiré sur la fiche : la liste le sait au retour.
    await tester.tap(find.text('Rubis'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Pareil pour moi (8)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pareil pour moi (8)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rien pour l’instant'), findsOneWidget);
  });

  testWidgets('supprimer et retirer un par un', (tester) async {
    await fill();
    await open(tester, const Size(400, 1400));
    expect(find.byType(FeelingPanel), findsNWidgets(4));
    expect(find.textContaining('ressentis inventés'), findsOneWidget);

    await tester.tap(find.byTooltip('Supprimer mon ressenti').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Garder'));
    await tester.pumpAndSettle();
    expect(find.text('Texte quartz'), findsOneWidget);
    await tester.tap(find.byTooltip('Supprimer mon ressenti').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(find.text('Texte quartz'), findsNothing);
    expect(find.textContaining('Quartz'), findsNothing);

    final withdraw = find.text('Retirer mon « pareil pour moi »');
    feelings.left = 0;
    await tester.tap(withdraw.last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Vote non retiré'), findsOneWidget);
    expect(withdraw, findsNWidgets(2));
    feelings.left = 1000;
    await tester.tap(withdraw.last);
    await tester.pumpAndSettle();
    expect(find.text('Elle me réveille.'), findsNothing);
    expect(await feelings.getMine(), hasLength(2));
  });

  testWidgets('tout effacer d\'un coup, après l\'avoir confirmé', (
    tester,
  ) async {
    await fill();
    await open(tester, const Size(400, 1400));
    await tester.tap(find.text('Tout effacer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('à supprimer : 2.'), findsOneWidget);
    expect(find.textContaining('à retirer : 2.'), findsOneWidget);
    await tester.tap(find.text('Garder'));
    await tester.pumpAndSettle();
    expect(find.byType(FeelingPanel), findsNWidgets(4));

    final gate = Completer<void>();
    feelings.gate = gate.future;
    await tester.tap(find.text('Tout effacer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Tout effacer'));
    await tester.pumpAndSettle();
    expect(find.text('Effacement… encore 4'), findsOneWidget);
    // Rien d'autre à toucher pendant ce temps.
    await tester.tap(find.byTooltip('Supprimer mon ressenti').first);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Tout est effacé.'), findsOneWidget);
    expect(find.byType(FeelingPanel), findsNothing);
    expect(await feelings.getMine(), isEmpty);
  });

  testWidgets('supprimer une correction, retirer une approbation', (
    tester,
  ) async {
    await fillCorrections();
    await open(tester, const Size(400, 1400));
    expect(find.byType(CorrectionPanel), findsNWidgets(3));
    expect(find.text('Dureté amethyst'), findsOneWidget);

    final delete = find.byTooltip('Supprimer ma correction');
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Garder'));
    await tester.pumpAndSettle();
    expect(find.text('Dureté amethyst'), findsOneWidget);
    corrections.working = false;
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Suppression impossible'), findsOneWidget);
    corrections.working = true;
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(find.text('Dureté amethyst'), findsNothing);

    await tester.tap(find.text('Retirer mon approbation').first);
    await tester.pumpAndSettle();
    expect(find.byType(CorrectionPanel), findsOneWidget);
    expect((await corrections.getMine()).single.author, 'Approuvée');

    await tester.tap(find.text('Tout effacer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Approbations données'), findsOneWidget);
    expect(find.textContaining('photos proposées'), findsNothing);
    await tester.tap(find.widgetWithText(TextButton, 'Tout effacer'));
    await tester.pumpAndSettle();
    expect(find.byType(CorrectionPanel), findsNothing);
    expect(await corrections.getMine(), isEmpty);
  });

  testWidgets('en panne, on peut réessayer', (tester) async {
    await fill();
    feelings.working = false;
    await open(tester, const Size(400, 900));
    expect(
      find.text('Ressentis et corrections indisponibles.'),
      findsOneWidget,
    );
    feelings.working = true;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.byType(FeelingPanel), findsWidgets);
  });

  testWidgets('petit téléphone, gros texte', (tester) async {
    await fill();
    await feelings.report((await feelings.getFeelings('ruby')).last);
    await fillCorrections();
    await corrections.report((await corrections.getCorrections('ruby')).last);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, const Size(320, 480));
    await tester.scrollUntilVisible(
      find.textContaining('Ce ressenti ne se montre plus'),
      200,
    );
    await tester.scrollUntilVisible(
      find.textContaining('Cette proposition ne se montre plus'),
      200,
    );
    await tester.scrollUntilVisible(find.text('Tout effacer'), 200);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en ligne : tout effacer me retire des tendances', (
    tester,
  ) async {
    await locator.reset();
    final firestore = MemoryFirestore();
    OnlineConnection connectionOf(String uid) {
      final auth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: uid, isAnonymous: true),
      );
      return OnlineConnection(() async => (firestore: firestore, auth: auth));
    }

    final connections = [connectionOf('ana'), connectionOf('bob')];
    final [ana, bob] = [...connections.map(FirebaseFeelingRepository.new)];
    final [anas, bobs] = [...connections.map(FirebaseCorrectionRepository.new)];
    await anas.setApproval(await propose(bobs, 'ruby'), approved: true);
    await propose(anas, 'amethyst');
    final other = await bob.publish(
      stoneId: 'ruby',
      author: 'Autre',
      words: {FeelingWord.joie},
    );
    await ana.setVote(other, voted: true);
    await ana.publish(
      stoneId: 'quartz',
      author: 'Essai',
      words: {FeelingWord.calme},
    );
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: ana,
      correctionRepository: anas,
    );
    await open(tester, const Size(400, 1800));
    expect(find.textContaining('resteront en ligne'), findsOneWidget);
    expect(find.byType(FeelingPanel), findsNWidgets(2));
    expect(find.byType(CorrectionPanel), findsNWidgets(2));
    await tester.tap(find.text('Tout effacer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Tout effacer'));
    await tester.pumpAndSettle();
    expect(find.text('Tout est effacé.'), findsOneWidget);
    final trends = await bob.getTrends();
    expect(trends.keys, ['ruby']);
    expect(trends['ruby']!.people, 1);
    expect(await bobs.getCorrections('amethyst'), isEmpty);
    expect((await bobs.getCorrections('ruby')).single.approvals, 0);
  });
}
