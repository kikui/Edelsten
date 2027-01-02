import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/views/note/note.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

void main() {
  late FlakyNotes notes;

  setUp(() {
    useMemoryStore();
    notes = FlakyNotes();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(sampleFeelings),
      ),
      noteRepository: notes,
    );
  });
  tearDown(() => locator.reset());

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openNotes(
    WidgetTester tester, {
    Size size = const Size(400, 900),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(MyApp(key: UniqueKey()));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Ouvrir le grimoire'));
    await tap(tester, find.text('Notes'));
  }

  final save = find.widgetWithText(FilledButton, 'Enregistrer');

  testWidgets('écrire une note, la lier, la modifier, la supprimer', (
    tester,
  ) async {
    await openNotes(tester);
    expect(find.text('Aucune note pour l’instant.'), findsOneWidget);

    await tap(tester, find.text('Nouvelle note'));
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'Portée au réveil.');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Lier à une pierre'));
    await tester.enterText(find.byType(TextField), 'emer');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    await tap(tester, find.text('Émeraude'));

    // En panne : on reste sur la page, rien de tapé n'est perdu.
    notes.working = false;
    await tap(tester, save);
    expect(find.textContaining('Enregistrement impossible'), findsOneWidget);
    expect(find.text('Portée au réveil.'), findsOneWidget);
    notes.working = true;
    await tap(tester, save);

    // Encore là quand on rouvre l'appli.
    await openNotes(tester);
    expect(find.text('Portée au réveil.'), findsOneWidget);
    expect(find.text('Émeraude'), findsOneWidget);

    await tap(tester, find.text('Portée au réveil.'));
    await tester.enterText(find.byType(TextField), 'Portée le soir.');
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Ne plus lier'));
    await tap(tester, save);
    expect(find.byType(NoteCard), findsOneWidget);
    expect(find.text('Portée le soir.'), findsOneWidget);
    expect(find.text('Émeraude'), findsNothing);

    await tap(tester, find.byTooltip('Supprimer la note'));
    await tap(tester, find.text('Garder'));
    expect(find.byType(NoteCard), findsOneWidget);
    await tap(tester, find.byTooltip('Supprimer la note'));
    await tap(tester, find.text('Supprimer'));
    expect(find.byType(NoteCard), findsNothing);
  });

  testWidgets('quitter avec un texte non enregistré demande d\'abord', (
    tester,
  ) async {
    await openNotes(tester);
    await tap(tester, find.text('Nouvelle note'));
    await tester.enterText(find.byType(TextField), 'Brouillon');
    await tester.pumpAndSettle();
    // Le retour du téléphone, puis la croix.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(tester, find.text('Rester'));
    expect(find.text('Brouillon'), findsOneWidget);
    await tap(tester, find.byTooltip('Fermer'));
    await tap(tester, find.text('Quitter'));
    expect(find.byType(NoteFormView), findsNothing);
    expect(await notes.getNotes(), isEmpty);

    // Rien de tapé : on sort sans question.
    await tap(tester, find.text('Nouvelle note'));
    await tap(tester, find.byTooltip('Fermer'));
    expect(find.byType(NoteFormView), findsNothing);
  });

  testWidgets('de la note à la fiche, et les notes de la pierre', (
    tester,
  ) async {
    await notes.save(text: 'Sur le rubis', stoneId: 'ruby');
    await notes.save(text: 'Sans pierre');
    await openNotes(tester);
    expect(find.byType(NoteCard), findsNWidgets(2));
    await tap(tester, find.widgetWithText(TextButton, 'Rubis'));

    final button = find.byTooltip('Mes notes sur cette pierre');
    expect(find.descendant(of: button, matching: find.text('1')), findsOne);
    await tap(tester, button);
    expect(find.text('Mes notes : Rubis'), findsOneWidget);
    expect(find.byType(NoteCard), findsOneWidget);

    await tap(tester, find.text('Nouvelle note'));
    expect(find.widgetWithText(InputChip, 'Rubis'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Encore le rubis');
    await tester.pumpAndSettle();
    await tap(tester, save);
    expect(find.byType(NoteCard), findsNWidgets(2));

    await tap(tester, find.byTooltip('Retour'));
    expect(find.descendant(of: button, matching: find.text('2')), findsOne);
    await tap(tester, find.byTooltip('Retour'));
    expect(find.byType(NoteCard), findsNWidgets(3));
  });

  testWidgets('chercher dans ses notes', (tester) async {
    await notes.save(text: 'Posée au réveil', stoneId: 'emerald');
    await openNotes(tester);
    // Une seule note : rien à chercher.
    expect(find.byType(TextField), findsNothing);
    await notes.save(text: '${'Loin. ' * 60}Un rêve bleu', stoneId: 'ruby');
    await openNotes(tester);
    final clear = find.byTooltip('Effacer la recherche');
    Future<void> search(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pumpAndSettle();
    }

    await search('emeraude');
    expect(find.text('1 note trouvée'), findsOneWidget);
    expect(find.text('Posée au réveil'), findsOneWidget);
    await search('reve');
    expect(find.text('2 notes trouvées'), findsOneWidget);
    await search('reve bleu');
    expect(find.textContaining(RegExp(r'^… .*Un rêve bleu$')), findsOneWidget);
    // Par un autre nom de la pierre, qui se montre ; puis avec une faute.
    final linked = find.widgetWithText(TextButton, 'Rubis · Corindon rouge');
    await search('corindon');
    expect(find.text('1 note trouvée'), findsOneWidget);
    expect(linked, findsOneWidget);
    await search('corrindon');
    expect(find.text('Aucune note à ce nom. Nom proche :'), findsOneWidget);
    expect(linked, findsOneWidget);
    await search('rubis');
    expect(find.widgetWithText(TextButton, 'Rubis'), findsOneWidget);
    await search('grenat');
    expect(find.text('Aucune note trouvée.'), findsOneWidget);
    expect(find.byType(NoteCard), findsNothing);
    await tap(tester, clear);
    expect(find.byType(NoteCard), findsNWidgets(2));
    // Le même bouton, redevenu une loupe, mène au champ.
    final field = tester.widget<TextField>(find.byType(TextField)).focusNode!;
    field.unfocus();
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Rechercher'));
    expect(field.hasFocus, isTrue);

    // La note trouvée s'ouvre en entier, et la recherche reste au retour.
    await search('reve bleu');
    await tap(tester, find.byType(NoteCard));
    expect(find.textContaining(RegExp('^Loin.')), findsOneWidget);
    await tap(tester, find.byTooltip('Fermer'));
    expect(find.text('1 note trouvée'), findsOneWidget);

    // Supprimer la note trouvée laisse le champ, pour revenir aux autres.
    await tap(tester, find.byTooltip('Supprimer la note'));
    await tap(tester, find.text('Supprimer'));
    expect(find.text('Aucune note trouvée.'), findsOneWidget);
    await tap(tester, clear);
    expect(find.text('Posée au réveil'), findsOneWidget);
  });

  testWidgets('notes illisibles : on ne peut que réessayer', (tester) async {
    notes.working = false;
    await openNotes(tester);
    expect(find.text('Notes illisibles.'), findsOneWidget);
    expect(find.text('Nouvelle note'), findsNothing);
    notes.working = true;
    await tap(tester, find.text('Réessayer'));
    expect(find.text('Nouvelle note'), findsOneWidget);
  });

  testWidgets('petit écran, grand texte, longue note', (tester) async {
    await notes.save(text: 'motsanscoupure' * 200, stoneId: 'obsidian');
    await openNotes(tester, size: const Size(320, 480), textScale: 2);
    expect(tester.takeException(), isNull);
    // En haut de la carte : son milieu est sous « Nouvelle note ».
    await tester.tapAt(
      tester.getTopLeft(find.byType(NoteCard)) + const Offset(40, 40),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ma note'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      save,
      400,
      maxScrolls: 100,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.takeException(), isNull);
  });
}
