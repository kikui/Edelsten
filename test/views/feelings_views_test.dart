import 'dart:async';
import 'dart:ui' show SemanticsFlags, Tristate;

import 'package:edelsten/core/french_date.dart';
import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/keyboard.dart';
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
        matching: find.byType(CustomScrollView),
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
        bundle: FakeBundle(sampleChakras),
      ),
    );
    await open(tester, 'ruby', const Size(320, 900));
    expect(tester.takeException(), isNull);
    expect(find.text('Chakras les plus cités'), findsOneWidget);
    expect(find.text('Cœur (8 personnes)'), findsOneWidget);
    expect(find.text('Troisième œil (8 personnes)'), findsOneWidget);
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
    await tester.pumpAndSettle(const Duration(seconds: 5));

    feelings.error = const GoneException();
    await tester.tap(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    expect(find.text('Pareil pour moi (7)'), findsNothing);
    expect(find.textContaining('vient d’être supprimé'), findsOneWidget);
  });

  testWidgets('sur un petit téléphone, la carte votée reste sous le doigt', (
    tester,
  ) async {
    await locator.reset();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(sampleRecurring),
      ),
    );
    await open(tester, 'emerald', const Size(360, 640));
    final vote = find.text('Pareil pour moi (0)');
    await tester.dragUntilVisible(
      vote,
      find.byType(CustomScrollView),
      const Offset(0, -60),
    );
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(vote);
    await tester.tap(vote);
    await tester.pumpAndSettle();
    // « Sommeil » devient une tendance : une barre de plus au-dessus.
    final voted = find.descendant(
      of: find.ancestor(
        of: find.textContaining('Dino'),
        matching: find.byType(FeelingCard),
      ),
      matching: find.text('Pareil pour moi (1)'),
    );
    expect(tester.getTopLeft(voted), before);
    await tester.tap(voted);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(vote), before);
  });

  testWidgets('publier ferme le clavier et dit que ça part', (tester) async {
    await open(tester, 'quartz', const Size(400, 1400));
    await tester.tap(find.text('Dire mon ressenti'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Calme'));
    await tester.enterText(find.byType(TextField).last, 'Essai');
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    final gate = feelings.publishGate = Completer<void>();
    await tester.tap(find.text('Publier'));
    await tester.pump();
    expect(find.text('Publication…'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    gate.complete();
    await tester.pumpAndSettle();
    expect(
      find.text('Essai (toi), le ${frenchDate(DateTime.now())}'),
      findsOne,
    );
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

  group('toucher une tendance', () {
    setUp(() async {
      await locator.reset();
      feelings = FlakyFeelings(
        SampleFeelingRepository(bundle: FakeBundle(sampleChakras)),
      );
      setupLocator(
        stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
        feelingRepository: feelings,
      );
    });

    final trend = find.descendant(
      of: find.byType(TrendBar),
      matching: find.text('Énergie'),
    );
    const about = '1 ressenti sur 2 parle de « Énergie »';

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets(
      'ne laisse que les ressentis qui en parlent, sans rien relire',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await open(tester, 'ruby', const Size(400, 1600));
        final reads = (feelings.feelingReads, feelings.trendReads);
        expect(find.byType(FeelingCard), findsNWidgets(2));
        SemanticsFlags flags() => tester.getSemantics(trend).flagsCollection;
        expect(flags().isButton, isTrue);
        expect(flags().isToggled, Tristate.isFalse);

        await tap(tester, trend);
        expect(find.text(about), findsOneWidget);
        expect(find.text('Elle me réveille.'), findsOneWidget);
        expect(find.byType(FeelingCard), findsOneWidget);
        expect(flags().isToggled, Tristate.isTrue);

        // Un chakra prend la place du mot.
        await tap(tester, find.text('Cœur (8 personnes)'));
        expect(
          find.text('1 ressenti sur 2 parle du chakra « Cœur »'),
          findsOneWidget,
        );
        expect(flags().isToggled, Tristate.isFalse);
        await tap(tester, find.text('Cœur (8 personnes)'));
        expect(find.byType(FeelingCard), findsNWidgets(2));

        // Le choix tient d'un onglet à l'autre.
        await tap(tester, trend);
        await tap(tester, find.text('Résumé'));
        await tap(tester, find.text('Ressentis'));
        expect(find.text(about), findsOneWidget);
        await tap(tester, find.text('Tout montrer'));
        expect(find.byType(FeelingCard), findsNWidgets(2));
        expect(find.text('Tout montrer'), findsNothing);
        expect((feelings.feelingReads, feelings.trendReads), reads);
        semantics.dispose();
      },
    );

    testWidgets('sur un petit écran, la réponse vient à l\'écran', (
      tester,
    ) async {
      await open(tester, 'ruby', const Size(320, 568));
      await tester.ensureVisible(trend);
      await tester.pumpAndSettle();
      expect(find.text('Elle me réveille.').hitTestable(), findsNothing);
      await tap(tester, trend);
      expect(tester.takeException(), isNull);
      expect(find.text(about).hitTestable(), findsOneWidget);
    });

    testWidgets('aucun à montrer : la fiche dit pourquoi', (tester) async {
      await open(tester, 'ruby', const Size(400, 1600));
      await tap(tester, trend);
      // Signalé, il quitte la fiche ; ses mots comptent encore.
      await tap(tester, find.byTooltip('Signaler ce ressenti'));
      await tap(tester, find.text('Signaler'));
      expect(
        find.text('Aucun ressenti montré ici ne parle de « Énergie ».'),
        findsOneWidget,
      );
      expect(find.textContaining('La tendance compte aussi'), findsOneWidget);
      expect(find.text('Personne n’a encore dit son ressenti.'), findsNothing);
      await tap(tester, find.text('Tout montrer'));
      expect(find.byType(FeelingCard), findsOneWidget);
    });

    testWidgets('au clavier, « Tout montrer » ne fait pas repartir du début', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: FocusRing(child: StoneView(uuidStone: 'ruby')),
        ),
      );
      await tester.pumpAndSettle();
      await tabTo(tester, trend);
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.text(about), findsOneWidget);
      await tabTo(tester, find.text('Tout montrer'));
      await press(tester, LogicalKeyboardKey.enter);
      expect(find.byType(FeelingCard), findsNWidgets(2));
      expect(isChosen(trend), isTrue);
    });
  });

  group('plus de 30 ressentis', () {
    setUp(() async {
      await locator.reset();
      feelings = FlakyFeelings(
        SampleFeelingRepository(bundle: FakeBundle(sampleMany)),
      );
      setupLocator(
        stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
        feelingRepository: feelings,
      );
    });

    final more = find.text('En voir d’autres');
    final cards = find.byType(FeelingCard, skipOffstage: false);
    const tall = Size(400, 20000);

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('dix de plus à chaque appui, à la suite, jusqu\'au bout', (
      tester,
    ) async {
      await open(tester, 'ruby', tall);
      expect(cards, findsNWidgets(30));
      final last = tester.getTopLeft(cards.last);
      final id = tester.widget<FeelingCard>(cards.last).feeling.id;
      await tap(tester, more);
      expect(cards, findsNWidgets(40));
      expect(tester.getTopLeft(cards.at(29)), last);
      expect(tester.widget<FeelingCard>(cards.at(29)).feeling.id, id);
      await tap(tester, more);
      expect(cards, findsNWidgets(45));
      expect(more, findsNothing);
      expect(find.text('Il n’y en a pas d’autres.'), findsOneWidget);
      expect(feelings.moreReads, 2);
    });

    testWidgets('une tendance sans ressenti montré trouve les siens', (
      tester,
    ) async {
      await open(tester, 'ruby', tall);
      final trend = find.descendant(
        of: find.byType(TrendBar),
        matching: find.text('Sommeil'),
      );
      await tap(tester, trend);
      expect(cards, findsNothing);
      expect(find.textContaining('appuie sur'), findsOneWidget);
      expect(feelings.moreReads, 0);
      await tap(tester, more);
      expect(cards, findsNWidgets(2));
      expect(
        find.text('2 ressentis sur 32 parlent de « Sommeil »'),
        findsOneWidget,
      );
      expect(more, findsNothing);
      // Sans choix, il en reste.
      await tap(tester, find.text('Tout montrer'));
      expect(cards, findsNWidgets(32));
      expect(more, findsOneWidget);
    });

    testWidgets('sans ressenti montré, le bouton vient à l\'écran avec la '
        'réponse, même couché', (tester) async {
      // Plus petit encore, `essai.telephone.js`, avec les vraies lettres : celles
      // des tests sont bien plus larges.
      for (final size in const [Size(740, 360), Size(667, 375)]) {
        await tester.pumpWidget(const SizedBox());
        await open(tester, 'ruby', size);
        final trend = find.descendant(
          of: find.byType(TrendBar),
          matching: find.text('Sommeil'),
        );
        await tester.ensureVisible(trend);
        await tester.pumpAndSettle();
        await tap(tester, trend);
        final reason = '$size';
        final about = find.textContaining('Aucun ressenti montré ici');
        expect(about.hitTestable(), findsOneWidget, reason: reason);
        expect(more.hitTestable(), findsOneWidget, reason: reason);
        expect(
          tester.getBottomLeft(more).dy,
          lessThanOrEqualTo(size.height),
          reason: reason,
        );
        await tap(tester, more);
        expect(cards, findsWidgets, reason: reason);
        expect(find.textContaining('2 ressentis sur 32'), findsOneWidget);
      }
    });

    testWidgets('illisible : le bouton reste, et marche ensuite', (
      tester,
    ) async {
      await open(tester, 'ruby', tall);
      feelings.working = false;
      await tap(tester, more);
      expect(find.textContaining('Impossible de lire'), findsOneWidget);
      expect(cards, findsNWidgets(30));
      feelings.working = true;
      await tap(tester, more);
      expect(cards, findsNWidgets(40));
    });

    testWidgets('au clavier, la suite commence aux nouveaux', (tester) async {
      tester.view.physicalSize = tall;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: FocusRing(child: StoneView(uuidStone: 'ruby')),
        ),
      );
      await tester.pumpAndSettle();
      Focus.of(tester.element(more)).requestFocus();
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.enter);
      expect(cards, findsNWidgets(40));
      expect(isChosen(cards.at(29)), isTrue);
      await press(tester, LogicalKeyboardKey.tab);
      expect(isChosen(cards.at(30)), isTrue);
    });

    testWidgets('aucun ressenti : pas de bouton', (tester) async {
      await open(tester, 'quartz', const Size(400, 1600));
      expect(more, findsNothing);
      expect(find.text('Il n’y en a pas d’autres.'), findsNothing);
    });
  });
}
