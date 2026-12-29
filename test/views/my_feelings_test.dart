import 'dart:async';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/firebase_feeling_repository.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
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

  setUp(() {
    useMemoryStore();
    feelings = _Limited(
      SampleFeelingRepository(bundle: FakeBundle(sampleFeelings)),
    );
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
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
    await tester.tap(find.text('Rubis'));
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

  testWidgets('en panne, on peut réessayer', (tester) async {
    await fill();
    feelings.working = false;
    await open(tester, const Size(400, 900));
    expect(find.text('Ressentis indisponibles.'), findsOneWidget);
    feelings.working = true;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.byType(FeelingPanel), findsWidgets);
  });

  testWidgets('petit téléphone, gros texte', (tester) async {
    await fill();
    await feelings.report((await feelings.getFeelings('ruby')).last);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, const Size(320, 480));
    await tester.scrollUntilVisible(
      find.textContaining('ne se montre plus'),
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
    FirebaseFeelingRepository appOf(String uid) {
      final auth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: uid, isAnonymous: true),
      );
      return FirebaseFeelingRepository(
        OnlineConnection(() async => (firestore: firestore, auth: auth)),
      );
    }

    final [ana, bob] = [appOf('ana'), appOf('bob')];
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
    );
    await open(tester, const Size(400, 1100));
    expect(find.textContaining('resteront en ligne'), findsOneWidget);
    expect(find.byType(FeelingPanel), findsNWidgets(2));
    await tester.tap(find.text('Tout effacer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Tout effacer'));
    await tester.pumpAndSettle();
    expect(find.text('Tout est effacé.'), findsOneWidget);
    final trends = await bob.getTrends();
    expect(trends.keys, ['ruby']);
    expect(trends['ruby']!.people, 1);
  });
}
