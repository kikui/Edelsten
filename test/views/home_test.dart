import 'dart:convert';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:edelsten/core/repositories/quote_repository.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/sample_request_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_corrections.dart';
import '../support/sample_feelings.dart';

void main() {
  late FlakyFeelings feelings;
  late FlakyCorrections corrections;
  late FlakyRequests requests;
  late FakeBundle quotes;
  late DateTime now;
  final opened = <Uri>[];

  void setUpWith(String json, {String proposals = '[]', String? catalog}) {
    useMemoryStore();
    corrections = FlakyCorrections(
      SampleCorrectionRepository(bundle: FakeBundle(proposals)),
    );
    feelings = FlakyFeelings(SampleFeelingRepository(bundle: FakeBundle(json)));
    setupLocator(
      stoneRepository: StoneRepository(
        bundle: FakeBundle(catalog ?? sampleCatalog),
      ),
      feelingRepository: feelings,
      correctionRepository: corrections,
      requestRepository: requests = FlakyRequests(
        SampleRequestRepository(bundle: FakeBundle('[]')),
      ),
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

    await tester.tap(find.byType(StoneTrendCard));
    await tester.pumpAndSettle();
    expect(find.text('Les plus partagés'), findsOneWidget);
    expect(find.byType(TrendBar), findsNWidgets(3));
    expect(find.text('2 personnes sur 10'), findsOneWidget);
    await tester.ensureVisible(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    expect(find.text('9 personnes sur 11'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('9 personnes sur 11'), findsOneWidget);
  });

  /// Quatre ressentis, un par pierre, sans aucune tendance.
  final four = jsonEncode({
    for (final (day, stone) in [
      'amethyst',
      'emerald',
      'obsidian',
      'quartz',
    ].indexed)
      stone: [
        {
          'author': 'Essai$day',
          'words': ['calme'],
          'text': 'Texte $day',
          'date': '2026-01-0${day + 1}',
          'votes': 0,
        },
      ],
  });

  testWidgets('voter sur place pour un des derniers ressentis', (tester) async {
    setUpWith(sampleFeelings);
    await start(tester, const Size(400, 1600));
    expect(find.text('Les derniers ressentis'), findsOneWidget);
    expect(find.byType(FeelingCard), findsNWidgets(2));
    // Le plus récent d'abord, même moins voté.
    expect(
      tester.getTopLeft(find.text('Pareil pour moi (1)')).dy,
      lessThan(tester.getTopLeft(find.text('Pareil pour moi (7)')).dy),
    );
    // Les tendances le disent déjà.
    expect(find.byType(CommunityNotice), findsOneWidget);

    await tester.tap(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    expect(find.text('Pareil pour moi (8)'), findsOneWidget);

    // Le nom de la pierre ouvre sa fiche, où mon vote compte.
    await tester.tap(find.widgetWithText(TextButton, 'Rubis').first);
    await tester.pumpAndSettle();
    expect(find.text('9 personnes sur 11'), findsNWidgets(2));
    await tester.tap(find.text('Pareil pour moi (8)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Pareil pour moi (7)'), findsOneWidget);
    expect(find.text('8 personnes sur 10'), findsOneWidget);
  });

  testWidgets('trois derniers ressentis d\'abord, les autres à la demande', (
    tester,
  ) async {
    setUpWith(four);
    await start(tester, const Size(400, 1800));
    expect(find.byType(FeelingCard), findsNWidgets(3));
    expect(find.text('Texte 0'), findsNothing);
    // Sans tendance au-dessus, c'est ici qu'on dit ce que c'est.
    expect(find.textContaining('pas des conseils de santé'), findsOneWidget);
    await tester.tap(find.text('Voir l’autre ressenti'));
    await tester.pumpAndSettle();
    expect(find.text('Texte 0'), findsOneWidget);

    await tester.tap(find.byTooltip('Signaler ce ressenti').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Signaler'));
    await tester.pumpAndSettle();
    expect(find.text('Texte 3'), findsNothing);
    expect(find.byType(FeelingCard), findsNWidgets(3));
  });

  testWidgets('le mien y est, et s\'y supprime', (tester) async {
    setUpWith(sampleFeelings);
    await feelings.publish(
      stoneId: 'quartz',
      author: 'Moi',
      words: {FeelingWord.calme},
    );
    await start(tester, const Size(400, 1600));
    expect(find.textContaining('Moi (toi)'), findsOneWidget);
    await tester.tap(find.byTooltip('Supprimer mon ressenti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Moi (toi)'), findsNothing);
    expect(await feelings.getFeelings('quartz'), isEmpty);
  });

  testWidgets('derniers ressentis illisibles : le reste s\'affiche', (
    tester,
  ) async {
    setUpWith(sampleFeelings, proposals: sampleCorrections);
    feelings.latestWorking = false;
    await start(tester, const Size(400, 1600));
    expect(find.byType(StoneTrendCard), findsOneWidget);
    expect(find.byType(CorrectionCard), findsOneWidget);
    expect(find.text('Derniers ressentis indisponibles.'), findsOneWidget);
    feelings.latestWorking = true;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.byType(FeelingCard), findsNWidgets(2));
  });

  testWidgets('rien n\'est lu avant d\'approcher du bas', (tester) async {
    setUpWith(
      jsonEncode({
        ...(jsonDecode(sampleFeelings) as Map<String, dynamic>),
        for (final MapEntry(:key, :value)
            in (jsonDecode(four) as Map<String, dynamic>).entries)
          key: [
            {...((value as List).single as Map), 'votes': 3},
          ],
      }),
      proposals: sampleCorrections,
    );
    await start(tester, const Size(400, 600));
    expect((feelings.latestReads, corrections.reads), (0, 0));
    await tester.drag(find.byType(ListView), const Offset(0, -570));
    await tester.pumpAndSettle();
    // Les derniers ressentis arrivent, sans ce qui les suit.
    expect((feelings.latestReads, corrections.reads), (1, 0));
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect((feelings.latestReads, corrections.reads), (1, 1));
  });

  testWidgets('approuver une correction depuis l\'accueil', (tester) async {
    setUpWith(sampleFeelings, proposals: sampleCorrections);
    await start(tester, const Size(400, 2200));
    // Celle déjà approuvée n'attend plus.
    expect(find.byType(CorrectionCard), findsOneWidget);
    expect(find.text('8,9'), findsOneWidget);
    expect(find.text('La fiche dit : 9'), findsOneWidget);
    expect(find.textContaining('approbations inventés'), findsOneWidget);
    await tester.tap(find.text('J’approuve (2)'));
    await tester.pumpAndSettle();
    expect(find.text('J’approuve (3)'), findsOneWidget);
    expect(find.text('Montrée sur la fiche.'), findsOneWidget);

    // Le nom de la pierre ouvre sa fiche ; au retour, plus rien n'attend.
    await tester.tap(find.widgetWithText(TextButton, 'Rubis').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Résumé'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Selon la communauté (3'), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('À approuver'), findsNothing);
    expect(find.byType(StoneTrendCard), findsOneWidget);
  });

  testWidgets('trois propositions d\'abord, les autres à la demande', (
    tester,
  ) async {
    setUpWith(
      sampleFeelings,
      proposals: jsonEncode([
        for (final stone in ['amethyst', 'emerald', 'obsidian', 'quartz'])
          {
            'stone': stone,
            'field': 'picture',
            'value': 'Une photographe',
            'license': 'CC0',
            'source': 'https://commons.wikimedia.org/wiki/File:$stone.jpg',
            'author': 'Essai',
            'date': '2026-01-01',
          },
      ]),
    );
    await start(tester, const Size(400, 3000));
    expect(find.byType(CorrectionCard), findsNWidgets(3));
    // Aucune photo ne se charge sans l'avoir demandé.
    expect(find.textContaining('Voir la photo'), findsNWidgets(3));
    await tester.tap(find.text('Voir l’autre'));
    await tester.pumpAndSettle();
    expect(find.byType(CorrectionCard), findsNWidgets(4));
    expect(find.text('Voir l’autre'), findsNothing);

    await tester.tap(find.byTooltip('Signaler cette photo').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Signaler'));
    await tester.pumpAndSettle();
    expect(find.byType(CorrectionCard), findsNWidgets(3));
  });

  /// Douze, toutes sur le rubis, de la plus ancienne à la plus récente.
  final twelve = jsonEncode([
    for (var day = 1; day <= 12; day++)
      {
        'stone': 'ruby',
        'field': 'hardness',
        'value': 'Jour $day',
        'source': 'https://fr.wikipedia.org/wiki/Rubis',
        'author': 'Essai $day',
        'date': '2026-01-${'$day'.padLeft(2, '0')}',
      },
  ]);

  testWidgets('les propositions plus anciennes, à la demande', (tester) async {
    setUpWith(sampleFeelings, proposals: twelve);
    await start(tester, const Size(400, 6000));
    // Un seul bouton à la fois : d'abord déplier les dix dernières.
    expect(find.text('Voir les plus anciennes'), findsNothing);
    await tester.tap(find.text('Voir les 7 autres'));
    await tester.pumpAndSettle();
    expect(find.byType(CorrectionCard), findsNWidgets(10));
    expect(corrections.reads, 1);

    corrections.working = false;
    await tester.tap(find.text('Voir les plus anciennes'));
    await tester.pumpAndSettle();
    expect(find.byType(CorrectionCard), findsNWidgets(10));
    expect(
      find.text('Propositions plus anciennes indisponibles.'),
      findsOneWidget,
    );
    corrections.working = true;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.byType(CorrectionCard), findsNWidgets(12));
    expect(find.text('Voir les plus anciennes'), findsNothing);
  });

  testWidgets('mon avis donné sur les dix dernières : la suite reste offerte', (
    tester,
  ) async {
    setUpWith(sampleFeelings);
    final recent = _TreatedCorrections(
      SampleCorrectionRepository(bundle: FakeBundle(twelve)),
    );
    await locator.unregister<CorrectionRepository>();
    locator.registerSingleton<CorrectionRepository>(recent);
    await start(tester, const Size(400, 6000));
    expect(find.text('À approuver'), findsOneWidget);
    expect(
      find.text('Rien à approuver parmi les plus récentes.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Voir les plus anciennes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('parmi les 10 suivantes'), findsOneWidget);
    await tester.tap(find.text('Voir les plus anciennes'));
    await tester.pumpAndSettle();
    // Toutes montrées d'emblée, sans un second bouton.
    expect(find.byType(CorrectionCard), findsNWidgets(12));
    await tester.tap(find.text('Voir les plus anciennes'));
    await tester.pumpAndSettle();
    expect(find.text('Rien de plus ancien à approuver.'), findsOneWidget);
    expect(find.text('Voir les plus anciennes'), findsNothing);
  });

  testWidgets('propositions illisibles : les tendances restent, on réessaye', (
    tester,
  ) async {
    setUpWith(sampleFeelings, proposals: sampleCorrections);
    corrections.working = false;
    await start(tester, const Size(400, 1700));
    expect(find.byType(StoneTrendCard), findsOneWidget);
    expect(
      find.text('Propositions à approuver indisponibles.'),
      findsOneWidget,
    );
    corrections.working = true;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.byType(CorrectionCard), findsOneWidget);
  });

  /// Quatre nouvelles pierres, de la plus récente à la plus ancienne : rubis,
  /// quartz, obsidienne, émeraude.
  final dated = datedCatalog({
    'amethyst': 90,
    'emerald': 4,
    'obsidian': 3,
    'quartz': 2,
    'ruby': 1,
  });

  List<String> newOnes(WidgetTester tester) => [
    for (final card in tester.widgetList<NewStoneCard>(
      find.byType(NewStoneCard),
    ))
      card.newStone.stone.title,
  ];

  testWidgets('les nouvelles pierres, puis la fiche de l\'une d\'elles', (
    tester,
  ) async {
    setUpWith(sampleFeelings, catalog: dated);
    await start(tester, const Size(400, 2400));
    expect(find.text('Nouvelles dans le grimoire'), findsOneWidget);
    expect(newOnes(tester), ['Rubis', 'Quartz', 'Obsidienne']);
    expect(find.text('Tu l’avais demandée'), findsNothing);
    await tester.tap(find.text('Voir l’autre nouvelle pierre'));
    await tester.pumpAndSettle();
    expect(newOnes(tester).last, 'Émeraude');

    await tester.tap(find.widgetWithText(NewStoneCard, 'Quartz'));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelles dans le grimoire'), findsNothing);
    expect(find.byTooltip('Retour'), findsOneWidget);
  });

  testWidgets('celle que j\'avais demandée passe en tête, et le dit', (
    tester,
  ) async {
    setUpWith(sampleFeelings, catalog: dated);
    final asked = await requests.support('emeraude');
    await start(tester, const Size(400, 2400));
    expect(newOnes(tester), ['Émeraude', 'Rubis', 'Quartz']);
    expect(
      find.descendant(
        of: find.widgetWithText(NewStoneCard, 'Émeraude'),
        matching: find.text('Tu l’avais demandée'),
      ),
      findsOneWidget,
    );
    expect(find.text('Tu l’avais demandée'), findsOneWidget);

    // Demande retirée ailleurs : l'accueil le sait au retour.
    await requests.withdraw(asked);
    await tester.tap(find.widgetWithText(NewStoneCard, 'Rubis'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(newOnes(tester), ['Rubis', 'Quartz', 'Obsidienne']);
  });

  testWidgets('communauté et demandes illisibles : les nouvelles restent', (
    tester,
  ) async {
    setUpWith(sampleFeelings, catalog: dated);
    feelings.working = false;
    requests.working = false;
    await start(tester, const Size(400, 2400));
    expect(find.text('Tendances indisponibles.'), findsOneWidget);
    expect(newOnes(tester), hasLength(3));
  });

  testWidgets('dépliées, elles le restent quand on descend puis remonte', (
    tester,
  ) async {
    setUpWith(sampleFeelings, catalog: dated);
    await start(tester, const Size(400, 600));
    final more = find.text('Voir l’autre nouvelle pierre');
    await tester.scrollUntilVisible(more, 100);
    await tester.ensureVisible(more);
    await tester.pumpAndSettle();
    await tester.tap(more);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.byType(NewStoneCard), findsNothing);
    await tester.scrollUntilVisible(
      find.widgetWithText(NewStoneCard, 'Émeraude'),
      -100,
    );
    expect(more, findsNothing);
  });

  testWidgets('aucune pierre récente : rien', (tester) async {
    setUpWith(sampleFeelings, catalog: datedCatalog({'amethyst': 1}));
    await start(tester, const Size(400, 2400));
    expect(find.text('Nouvelles dans le grimoire'), findsNothing);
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
      proposals: sampleCorrections,
    );
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester, const Size(320, 480));
    expect(tester.takeException(), isNull);
    expect(find.text('Ouvrir le grimoire').hitTestable(), findsOneWidget);
    await tester.scrollUntilVisible(find.byType(StoneTrendCard), 100);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.byType(CorrectionCard), 100);
    expect(tester.takeException(), isNull);
  });
}

/// J'ai déjà donné mon avis sur les vingt dernières ; douze les précèdent.
class _TreatedCorrections extends FlakyCorrections {
  _TreatedCorrections(super.real);

  int _pages = 1;

  @override
  Future<PendingList> getPending({bool older = false}) async {
    if (older) _pages++;
    if (_pages < 3) return (corrections: <Correction>[], more: true);
    final all = await super.getPending(older: true);
    return (corrections: all.corrections, more: _pages == 3);
  }
}
