import 'dart:convert';

import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/views/note/note.dart';
import 'package:edelsten/views/stone/compare_view.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';

void main() {
  late FlakyFeelings feelings;
  late FlakyCorrections corrections;

  setUp(() {
    useMemoryStore();
    List<Map<String, Object>> said(
      List<String> words,
      int votes, [
      List<String> chakras = const [],
    ]) => [
      {
        'author': 'A',
        'words': words,
        'chakras': chakras,
        'date': '2026-05-02',
        'votes': votes,
      },
    ];
    feelings = FlakyFeelings(
      SampleFeelingRepository(
        bundle: FakeBundle(
          jsonEncode({
            'ruby': said(['energie', 'courage'], 7, ['racine', 'coeur']),
            'quartz': said(['energie', 'joie'], 3, ['coeur']),
            'emerald': said(['calme'], 5),
          }),
        ),
      ),
    );
    corrections = FlakyCorrections(
      SampleCorrectionRepository(bundle: FakeBundle('[]')),
    );
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
      correctionRepository: corrections,
    );
  });
  tearDown(() => locator.reset());

  Future<void> openRuby(
    WidgetTester tester, {
    Size size = const Size(390, 1600),
    double scale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.defaultRouteNameTestValue = '/stones/ruby';
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String title) =>
      tap(tester, find.widgetWithText(ListTile, title));

  Future<void> compareWith(WidgetTester tester, String title) async {
    await tap(tester, find.byTooltip('Comparer avec une autre pierre'));
    await pick(tester, title);
  }

  Finder inCompare(Finder finder) =>
      find.descendant(of: find.byType(CompareView), matching: finder);

  /// La carte d'une pierre, en tête de la comparaison.
  Finder head(String title) => inCompare(
    find.ancestor(of: find.text(title), matching: find.byType(InkWell)),
  );

  String opened(WidgetTester tester) =>
      tester.widget<StoneView>(find.byType(StoneView)).uuidStone;

  testWidgets('les deux pierres côte à côte, avec ce qu\'elles partagent', (
    tester,
  ) async {
    await openRuby(tester);
    await compareWith(tester, 'Quartz');

    expect(inCompare(find.text('Rubis')), findsOneWidget);
    expect(inCompare(find.text('Quartz')), findsOneWidget);
    // Côte à côte : à la même hauteur, la fiche d'où l'on vient à gauche.
    final ruby = tester.getTopLeft(head('Rubis'));
    final quartz = tester.getTopLeft(head('Quartz'));
    expect(quartz.dy, ruby.dy);
    expect(quartz.dx, greaterThan(ruby.dx));

    // Ressentis et chakras, en personnes.
    expect(inCompare(find.byType(TrendBar)), findsNWidgets(4));
    expect(inCompare(find.text('8 personnes sur 8')), findsNWidgets(2));
    expect(inCompare(find.text('4 personnes sur 4')), findsNWidgets(2));
    expect(inCompare(find.text('En commun : Énergie')), findsOneWidget);
    expect(
      inCompare(find.text('Racine (8 personnes)\nCœur (8 personnes)')),
      findsOneWidget,
    );
    expect(inCompare(find.text('En commun : Cœur')), findsOneWidget);
    expect(inCompare(find.byType(CommunityNotice)), findsOneWidget);

    // Les données des fiches.
    for (final text in [
      'Rouge',
      'Incolore, Blanc',
      '9',
      '7',
      'La plus dure : Rubis',
      'Oxydes',
      'Silicates',
      'Birmanie, Mozambique',
      'Non renseigné',
    ]) {
      expect(inCompare(find.text(text)), findsOneWidget, reason: text);
    }
  });

  testWidgets('comparer ne lit rien de plus', (tester) async {
    await openRuby(tester);
    final trendReads = feelings.trendReads;
    final correctionReads = corrections.reads;
    // Une lecture échouerait : rien ne doit être demandé.
    feelings.working = false;
    corrections.working = false;

    await compareWith(tester, 'Quartz');
    await tap(tester, inCompare(find.text('Changer la seconde pierre')));
    await pick(tester, 'Émeraude');

    expect(inCompare(find.text('6 personnes sur 6')), findsOneWidget);
    expect(feelings.trendReads, trendReads);
    expect(corrections.reads, correctionReads);
  });

  testWidgets('on ne compare pas une pierre à elle-même', (tester) async {
    await openRuby(tester);
    await tap(tester, find.byTooltip('Comparer avec une autre pierre'));
    expect(find.text('Comparer avec…'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Quartz'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Rubis'), findsNothing);

    // Renoncer laisse sur la fiche.
    await tap(tester, find.byTooltip('Fermer'));
    expect(find.byType(StonePickerView), findsNothing);
    expect(find.byType(CompareView), findsNothing);
    expect(opened(tester), 'ruby');
  });

  testWidgets('des pierres sans rien en commun le disent sans titre vide', (
    tester,
  ) async {
    await openRuby(tester);
    await compareWith(tester, 'Obsidienne');
    expect(inCompare(find.text('Rien de partagé pour l’instant.')), findsOne);
    expect(inCompare(find.text('Aucun pour l’instant.')), findsOne);
    expect(inCompare(find.textContaining('En commun')), findsNothing);
  });

  testWidgets('même famille, même dureté', (tester) async {
    await openRuby(tester);
    await compareWith(tester, 'Quartz');
    await tap(tester, inCompare(find.text('Changer la seconde pierre')));
    await pick(tester, 'Améthyste');
    await tap(tester, head('Améthyste'));
    await compareWith(tester, 'Quartz');
    expect(inCompare(find.text('Même dureté')), findsOneWidget);
    expect(inCompare(find.text('En commun : Silicates')), findsOneWidget);
  });

  testWidgets('chaque pierre mène à sa fiche', (tester) async {
    await openRuby(tester);
    await compareWith(tester, 'Quartz');
    await tap(tester, head('Rubis'));
    expect(find.byType(CompareView), findsNothing);
    expect(opened(tester), 'ruby');

    await compareWith(tester, 'Quartz');
    await tap(tester, head('Quartz'));
    expect(find.byType(CompareView), findsNothing);
    expect(opened(tester), 'quartz');

    // La pierre d'avant est dessous : y revenir, pas l'ouvrir une seconde fois.
    await compareWith(tester, 'Rubis');
    await tap(tester, head('Rubis'));
    expect(opened(tester), 'ruby');
    await tap(tester, find.byTooltip('Retour'));
    expect(find.byType(StoneView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tendances illisibles : les données restent, on réessaie', (
    tester,
  ) async {
    feelings.working = false;
    await openRuby(tester);
    await compareWith(tester, 'Quartz');
    expect(inCompare(find.text('Tendances indisponibles.')), findsOneWidget);
    expect(inCompare(find.text('La plus dure : Rubis')), findsOneWidget);

    feelings.working = true;
    await tap(tester, inCompare(find.text('Réessayer')));
    expect(inCompare(find.byType(TrendBar)), findsNWidgets(4));
  });

  testWidgets('sur un petit téléphone, toujours côte à côte', (tester) async {
    await openRuby(tester, size: const Size(320, 568));
    await compareWith(tester, 'Quartz');
    expect(
      tester.getTopLeft(head('Quartz')).dy,
      tester.getTopLeft(head('Rubis')).dy,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('en grand texte sur un petit téléphone, l\'une sous l\'autre, '
      'chaque donnée avec le nom de sa pierre', (tester) async {
    await openRuby(tester, size: const Size(320, 2400), scale: 2);
    await compareWith(tester, 'Quartz');
    expect(
      tester.getTopLeft(head('Quartz')).dy,
      greaterThan(tester.getBottomLeft(head('Rubis')).dy),
    );
    await tester.scrollUntilVisible(
      inCompare(find.text('Oxydes')),
      200,
      scrollable: inCompare(find.byType(Scrollable)),
    );
    expect(inCompare(find.text('Rubis')), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un lecteur d\'écran entend le nom avec la donnée', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openRuby(tester);
    await compareWith(tester, 'Quartz');
    expect(find.bySemanticsLabel(RegExp(r'^Rubis :\nOxydes$')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^Quartz :\nSilicates$')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('sur un ordinateur, au milieu de l\'écran', (tester) async {
    await openRuby(tester, size: const Size(1366, 768));
    await compareWith(tester, 'Quartz');
    final left = tester.getRect(head('Rubis'));
    final right = tester.getRect(head('Quartz'));
    expect(right.top, left.top);
    expect(right.right - left.left, lessThanOrEqualTo(readableWidth));
    expect((left.left + right.right) / 2, 683);
  });
}
