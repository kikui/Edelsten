import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:edelsten/core/commons_file.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/draft_repository.dart';
import 'package:edelsten/core/repositories/firebase_correction_repository.dart';
import 'package:edelsten/core/repositories/firebase_feeling_repository.dart';
import 'package:edelsten/core/repositories/firebase_request_repository.dart';
import 'package:edelsten/core/repositories/quote_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/services/daily_quota.dart';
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

Future<Map<String, dynamic>?> keptDraft(String id) =>
    locator<DraftRepository>().read(id);

/// La communauté en ligne, un jour où l'offre gratuite de Firebase est épuisée.
void main() {
  late MemoryFirestore firestore;
  late bool readsRefused;
  late DailyQuota quota;

  void start() {
    quota = DailyQuota(now: () => DateTime.utc(2026, 12, 30, 20));
    final online = OnlineConnection(
      () async => readsRefused
          ? throw FirebaseException(
              plugin: 'cloud_firestore',
              code: 'unavailable',
            )
          : (
              firestore: firestore,
              auth: MockFirebaseAuth(
                signedIn: true,
                mockUser: MockUser(uid: 'ana', isAnonymous: true),
              ),
            ),
      quota: quota,
      readsExhausted: () async => readsRefused,
    );
    setupLocator(
      dailyQuota: quota,
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: FirebaseFeelingRepository(online),
      correctionRepository: FirebaseCorrectionRepository(online),
      requestRepository: FirebaseRequestRepository(online),
      quoteRepository: QuoteRepository(bundle: FakeBundle(null)),
      commonsLookup: (file) async =>
          (file: file, author: 'Autrice inventée', license: 'CC0'),
    );
  }

  setUp(() {
    firestore = MemoryFirestore();
    readsRefused = false;
    useMemoryStore();
    start();
  });
  tearDown(() => locator.reset());

  Future<void> open(WidgetTester tester, [String? route]) async {
    tester.view.physicalSize = const Size(480, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MyApp(key: UniqueKey()));
    if (route != null) {
      tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
    }
    await tester.pumpAndSettle();
  }

  /// L'appli fermée puis rouverte, le stockage de l'appareil gardé.
  Future<void> reopen(WidgetTester tester, String route) async {
    await tester.pumpWidget(const SizedBox());
    await locator.reset();
    start();
    await open(tester, route);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  // Calculés comme l'appli : l'heure dépend de l'appareil qui lance le test.
  final reset = DateTime.utc(2026, 12, 31, 8);
  final later = momentText(reset, link: 'après');
  final back = momentText(reset, link: 'vers');
  final blamed = find.textContaining('connexion');
  final publish = find.widgetWithText(FilledButton, 'Publier');

  testWidgets('lecture : l\'accueil dit pourquoi et quand, puis se relit', (
    tester,
  ) async {
    readsRefused = true;
    await open(tester);
    expect(
      find.textContaining('Tendances indisponibles : $quotaReached.'),
      findsOneWidget,
    );
    expect(find.textContaining('La communauté revient $back.'), findsOneWidget);
    expect(
      find.textContaining('à approuver indisponibles : de retour $back.'),
      findsOneWidget,
    );
    expect(blamed, findsNothing);

    readsRefused = false;
    await tap(tester, find.text('Réessayer').first);
    expect(find.textContaining('Pas encore de tendance'), findsOneWidget);
    // Ce qui n'a pas été relu n'accuse pas le réseau pour autant.
    expect(blamed, findsNothing);
  });

  testWidgets('lecture : la fiche garde ses faits', (tester) async {
    readsRefused = true;
    await open(tester, RoutesNames.stone('ruby'));
    expect(
      find.textContaining('Ressentis indisponibles : $quotaReached.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Résumé'));
    expect(find.textContaining('Oxydes'), findsWidgets);
    expect(
      find.textContaining('Corrections indisponibles : $quotaReached.'),
      findsOneWidget,
    );
    expect(blamed, findsNothing);
  });

  testWidgets('vote : il s\'enlève, et on dit quand réessayer', (tester) async {
    final bob = FirebaseFeelingRepository(
      OnlineConnection(
        () async => (
          firestore: firestore,
          auth: MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(uid: 'bob', isAnonymous: true),
          ),
        ),
      ),
    );
    await bob.publish(
      stoneId: 'ruby',
      author: 'Bob',
      words: {FeelingWord.calme},
    );
    await open(tester, RoutesNames.stone('ruby'));
    // Les écritures ont leur propre limite : lire marche encore.
    firestore.writesRefused = true;
    await tap(tester, find.text('Pareil pour moi (0)'));
    expect(
      find.text('Vote non enregistré : $quotaReached. Réessaye $later.'),
      findsOneWidget,
    );
    expect(find.text('Pareil pour moi (0)'), findsOneWidget);
  });

  testWidgets('publication : le ressenti est gardé, même appli fermée', (
    tester,
  ) async {
    await open(tester, RoutesNames.stone('quartz'));
    await tap(tester, find.text('Dire mon ressenti'));
    await tap(tester, find.widgetWithText(FilterChip, 'Calme'));
    await tap(tester, find.widgetWithText(FilterChip, 'Cœur'));
    await tester.enterText(find.byType(TextField).first, 'Mon texte');
    await tester.enterText(find.byType(TextField).last, 'Essai');
    await tester.pumpAndSettle();
    firestore.writesRefused = true;
    await tap(tester, publish);
    expect(
      find.text('Publication impossible : $quotaReached. Réessaye $later.'),
      findsOneWidget,
    );
    expect(find.text('Mon texte'), findsOneWidget);
    expect(find.textContaining('Brouillon gardé'), findsOneWidget);

    // Quitter ne perd rien : aucune question.
    await tap(tester, find.byTooltip('Fermer'));
    expect(find.text('Dire mon ressenti'), findsOneWidget);

    await reopen(tester, RoutesNames.stone('quartz'));
    await tap(tester, find.text('Dire mon ressenti'));
    expect(find.text('Mon texte'), findsOneWidget);
    expect(find.text('Essai'), findsOneWidget);
    for (final chosen in ['Calme', 'Cœur']) {
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, chosen))
            .selected,
        isTrue,
      );
    }

    // Changé depuis : quitter perdrait le changement.
    await tester.enterText(find.byType(TextField).first, 'Mieux dit');
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Fermer'));
    await tap(tester, find.text('Rester'));

    firestore.writesRefused = false;
    await tap(tester, publish);
    expect(find.textContaining('Mieux dit'), findsOneWidget);
    expect(await keptDraft('feeling/quartz'), isNull);
  });

  testWidgets('le brouillon d\'une correction revient, ou s\'efface', (
    tester,
  ) async {
    await open(tester, RoutesNames.stone('ruby'));
    await tap(tester, find.text('Résumé'));
    await tap(tester, find.text('Proposer une correction'));
    await tap(tester, find.widgetWithText(ChoiceChip, 'Famille'));
    await tester.enterText(find.byType(TextField).at(0), 'Autre famille');
    await tester.enterText(
      find.byType(TextField).at(1),
      'https://fr.wikipedia.org/wiki/Exemple',
    );
    await tester.enterText(find.byType(TextField).at(2), 'Essai');
    await tester.pumpAndSettle();
    firestore.writesRefused = true;
    await tap(tester, publish);
    expect(find.textContaining('Réessaye $later.'), findsOneWidget);
    await tap(tester, find.byTooltip('Fermer'));

    await tap(tester, find.text('Proposer une correction'));
    expect(find.text('Autre famille'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Famille'))
          .selected,
      isTrue,
    );
    await tap(tester, find.text('Effacer le brouillon'));
    await tap(tester, find.widgetWithText(TextButton, 'Effacer'));
    expect(find.text('Autre famille'), findsNothing);
    expect(find.textContaining('Brouillon'), findsNothing);
    expect(await keptDraft('correction/ruby'), isNull);
  });

  testWidgets('le lien d\'une photo est gardé', (tester) async {
    final link = CommonsFile.named('Pierre inventée.jpg')!.url;
    await open(tester, RoutesNames.stone('ruby'));
    await tap(tester, find.text('Photos'));
    await tap(tester, find.text('Proposer une photo'));
    await tester.enterText(find.byType(TextField), link);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Chercher la photo'));
    await tester.enterText(find.byType(TextField).last, 'Essai');
    await tester.pumpAndSettle();
    firestore.writesRefused = true;
    await tap(tester, publish);
    expect(find.textContaining('Réessaye $later.'), findsOneWidget);
    await tap(tester, find.byTooltip('Fermer'));
    await tap(tester, find.text('Proposer une photo'));
    expect(find.text(link), findsOneWidget);
  });

  testWidgets('une panne ordinaire ne garde pas de brouillon', (tester) async {
    await open(tester, RoutesNames.stone('quartz'));
    await tap(tester, find.text('Dire mon ressenti'));
    await tap(tester, find.widgetWithText(FilterChip, 'Calme'));
    await tester.enterText(find.byType(TextField).last, 'Essai');
    await tester.pumpAndSettle();
    firestore.writesRefused = true;
    firestore.refusal = 'unavailable';
    await tap(tester, publish);
    expect(find.text('Publication impossible, réessaye.'), findsOneWidget);
    expect(find.textContaining('Brouillon'), findsNothing);
    await tap(tester, find.byTooltip('Fermer'));
    expect(find.textContaining('sera perdu'), findsOneWidget);
  });

  testWidgets('ni la communauté d\'exemple ni Commons n\'ont cette limite', (
    tester,
  ) async {
    quota.exhaust();
    expect(failureText('Raté', isSample: true), 'Raté, réessaye.');
    expect(
      failureText('Raté', isSample: false, community: false),
      'Raté, réessaye.',
    );
    await tester.pumpWidget(
      MaterialApp(home: RetryMessage('Notes illisibles.', onRetry: () {})),
    );
    expect(find.text('Notes illisibles.'), findsOneWidget);
  });

  testWidgets('une pierre demandée reste en brouillon, puis se publie', (
    tester,
  ) async {
    firestore.writesRefused = true;
    await open(tester, RoutesNames.requests);
    await tester.enterText(find.byType(TextField), 'Séraphinite');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demander cette pierre'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Demande impossible : la limite'),
      findsOneWidget,
    );
    expect(find.textContaining('Brouillon gardé'), findsOneWidget);
    expect(await keptDraft('request'), {'name': 'Séraphinite'});

    firestore.writesRefused = false;
    await open(tester, RoutesNames.requests);
    expect(find.widgetWithText(TextField, 'Séraphinite'), findsOneWidget);
    await tester.tap(find.text('Demander cette pierre'));
    await tester.pumpAndSettle();
    expect(find.byType(RequestPanel), findsOneWidget);
    expect(find.textContaining('Brouillon gardé'), findsNothing);
    expect(await keptDraft('request'), isNull);
  });

  testWidgets('demandes illisibles : dit pourquoi et quand revenir', (
    tester,
  ) async {
    readsRefused = true;
    await open(tester, RoutesNames.requests);
    expect(
      find.textContaining('Demandes indisponibles : la limite'),
      findsOneWidget,
    );
  });
}
