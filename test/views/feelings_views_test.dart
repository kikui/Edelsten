import 'dart:convert';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

void main() {
  late FlakyFeelings feelings;

  setUp(() {
    useMemoryStore();
    feelings = FlakyFeelings(
      SampleFeelingRepository(bundle: FakeBundle(sampleFeelings)),
    );
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
    );
  });
  tearDown(() => locator.reset());

  Future<void> open(WidgetTester tester, String stoneId, Size size) async {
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
  }

  /// Sur un petit écran, les tendances passent devant le bouton.
  Future<void> scrollToWrite(WidgetTester tester) async {
    await tester.dragUntilVisible(
      find.text('Dire mon ressenti'),
      find.descendant(
        of: find.byType(FeelingsStoneWidget),
        matching: find.byType(ListView),
      ),
      const Offset(0, -60),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('écrire son ressenti, le retrouver, le supprimer', (
    tester,
  ) async {
    const size = Size(400, 1400);
    await open(tester, 'quartz', size);
    expect(find.text('Personne n’a encore dit son ressenti.'), findsOneWidget);
    expect(find.textContaining('ressentis inventés'), findsOneWidget);

    await tester.tap(find.text('Dire mon ressenti'));
    await tester.pumpAndSettle();
    final publish = find.widgetWithText(FilledButton, 'Publier');
    expect(tester.widget<FilledButton>(publish).onPressed, isNull);
    await tester.tap(find.widgetWithText(FilterChip, 'Calme'));
    await tester.tap(find.widgetWithText(FilterChip, 'Sommeil'));
    await tester.pumpAndSettle();
    expect(find.text('Choisis un pseudo.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Je dors mieux.');
    await tester.enterText(find.byType(TextField).last, 'Essai');
    await tester.pumpAndSettle();

    // En panne : on reste sur la page, rien de tapé n'est perdu.
    feelings.working = false;
    await tester.tap(publish);
    await tester.pumpAndSettle();
    expect(find.textContaining('Publication impossible'), findsOneWidget);
    expect(find.text('Je dors mieux.'), findsOneWidget);
    feelings.working = true;
    await tester.tap(publish);
    await tester.pumpAndSettle();

    for (final reopened in [false, true]) {
      if (reopened) await open(tester, 'quartz', size);
      expect(find.byType(FeelingCard), findsOneWidget);
      expect(find.textContaining('Essai (toi)'), findsOneWidget);
      expect(find.text('Je dors mieux.'), findsOneWidget);
      expect(find.text('Dire mon ressenti'), findsNothing);
      expect(find.textContaining('Pareil pour moi'), findsNothing);
    }

    await tester.tap(find.byTooltip('Supprimer mon ressenti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Garder'));
    await tester.pumpAndSettle();
    expect(find.byType(FeelingCard), findsOneWidget);
    await tester.tap(find.byTooltip('Supprimer mon ressenti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(find.byType(FeelingCard), findsNothing);

    // Le pseudo est proposé la fois suivante.
    await tester.tap(find.text('Dire mon ressenti'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Essai'), findsOneWidget);
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(find.text('Dire mon ressenti'), findsOneWidget);
  });

  testWidgets(
    'citer des chakras, avec les ressentis et jamais parmi les faits',
    (tester) async {
      const size = Size(400, 1400);
      await open(tester, 'ruby', size);
      expect(find.textContaining('Chakra'), findsNothing);
      await tester.tap(find.text('Dire mon ressenti'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Calme'));
      for (final label in ['Gorge', 'Cœur', 'Racine', 'Racine']) {
        await tester.tap(find.widgetWithText(FilterChip, label));
        await tester.pumpAndSettle();
      }
      await tester.enterText(find.byType(TextField).last, 'Essai');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Publier'));
      await tester.pumpAndSettle();
      expect(find.text('Chakras : Cœur, Gorge'), findsOneWidget);
      // Une seule personne n'est pas une tendance.
      expect(find.text('Chakras les plus cités'), findsNothing);

      for (final tab in ['Résumé', 'Histoires', 'Sources']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(RegExp('chakra', caseSensitive: false)),
          findsNothing,
        );
      }
    },
  );

  testWidgets('les chakras les plus cités, sur un petit écran aussi', (
    tester,
  ) async {
    await locator.reset();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(
          jsonEncode({
            'ruby': [
              {
                'author': 'Essai',
                'words': ['joie'],
                'chakras': ['oeil', 'plexus', 'coeur', 'racine'],
                'date': '2026-05-02',
                'votes': 3,
              },
              {
                'author': 'Autre',
                'words': ['joie'],
                'chakras': ['oeil'],
                'date': '2026-05-02',
                'votes': 1,
              },
            ],
          }),
        ),
      ),
    );
    await open(tester, 'ruby', const Size(320, 900));
    expect(tester.takeException(), isNull);
    expect(find.text('Chakras les plus cités'), findsOneWidget);
    expect(
      find.text(
        'Troisième œil (6 personnes), Racine (4 personnes), '
        'Plexus solaire (4 personnes)',
      ),
      findsOneWidget,
    );
  });

  testWidgets('voter « pareil pour moi », puis retirer son vote', (
    tester,
  ) async {
    await open(tester, 'ruby', const Size(400, 1400));
    await tester.tap(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    expect(find.text('Pareil pour moi (8)'), findsOneWidget);

    await tester.tap(find.text('Résumé'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ressentis'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pareil pour moi (8)'));
    await tester.pumpAndSettle();
    expect(find.text('Pareil pour moi (7)'), findsOneWidget);

    feelings.working = false;
    await tester.tap(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    expect(find.text('Pareil pour moi (7)'), findsOneWidget);
    expect(find.textContaining('Vote non enregistré'), findsOneWidget);
  });

  testWidgets('un texte ou un pseudo refusé ne se publie pas', (tester) async {
    await open(tester, 'quartz', const Size(400, 1400));
    await tester.tap(find.text('Dire mon ressenti'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Calme'));
    final publish = find.widgetWithText(FilledButton, 'Publier');
    bool canPublish() => tester.widget<FilledButton>(publish).onPressed != null;
    Future<void> type(Finder field, String text) async {
      await tester.enterText(field, text);
      await tester.pumpAndSettle();
    }

    final text = find.byType(TextField).first;
    final author = find.byType(TextField).last;
    await type(author, 'Essai');
    expect(canPublish(), isTrue);
    await type(text, 'Achète sur www.example.org');
    expect(find.text('Pas de lien.'), findsOneWidget);
    expect(canPublish(), isFalse);
    await type(text, 'Je dors mieux.');
    expect(canPublish(), isTrue);
    await type(author, 'c0nnard');
    expect(find.textContaining('Pas d’insulte'), findsOneWidget);
    expect(canPublish(), isFalse);
    await type(author, 'Essai');
    await tester.tap(publish);
    await tester.pumpAndSettle();
    expect(find.text('Je dors mieux.'), findsOneWidget);
    // Le mien ne se signale pas.
    expect(find.byTooltip('Signaler ce ressenti'), findsNothing);
  });

  testWidgets('signaler un ressenti, après confirmation', (tester) async {
    await open(tester, 'ruby', const Size(400, 1400));
    Future<void> report(String answer) async {
      await tester.tap(find.byTooltip('Signaler ce ressenti').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
    }

    await report('Annuler');
    expect(find.text('Elle me réveille.'), findsOneWidget);
    feelings.working = false;
    await report('Signaler');
    expect(find.textContaining('Signalement impossible'), findsOneWidget);
    expect(find.text('Elle me réveille.'), findsOneWidget);
    ScaffoldMessenger.of(tester.element(find.byType(FeelingsStoneWidget)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    feelings.working = true;
    await report('Signaler');
    expect(find.text('Ressenti signalé, merci.'), findsOneWidget);
    expect(find.text('Elle me réveille.'), findsNothing);
    await open(tester, 'ruby', const Size(400, 1400));
    expect(find.byType(FeelingCard), findsOneWidget);
  });

  testWidgets('ressentis illisibles : la fiche reste, on peut réessayer', (
    tester,
  ) async {
    feelings.working = false;
    await open(tester, 'ruby', const Size(320, 480));
    expect(tester.takeException(), isNull);
    expect(find.text('Rubis'), findsOneWidget);
    feelings.working = true;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    await scrollToWrite(tester);
    expect(find.text('Dire mon ressenti').hitTestable(), findsOneWidget);
  });

  testWidgets('un long ressenti et le formulaire tiennent sur un petit écran', (
    tester,
  ) async {
    await feelings.publish(
      stoneId: 'quartz',
      author: 'W' * Feeling.maxAuthorLength,
      words: FeelingWord.values.toSet(),
      chakras: Chakra.values.toSet(),
      text: 'mot' * 160,
    );
    await open(tester, 'quartz', const Size(320, 480));
    expect(tester.takeException(), isNull);
    await open(tester, 'ruby', const Size(320, 480));
    await scrollToWrite(tester);
    await tester.tap(find.text('Dire mon ressenti'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Publier'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
