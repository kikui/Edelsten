import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/sample_request_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/note/note.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/readability.dart';
import '../support/sample_catalog.dart';
import '../support/sample_corrections.dart';
import '../support/sample_feelings.dart';
import '../support/sample_requests.dart';

/// Les formulaires et les recherches sur un téléphone couché, clavier ouvert :
/// une centaine de pixels de haut pour le champ et son bouton.
void main() {
  late FlakyFeelings feelings;
  late FlakyNotes notes;
  late FlakyCorrections corrections;
  late FlakyRequests requests;

  setUpAll(loadRoboto);

  setUp(() {
    useMemoryStore();
    feelings = FlakyFeelings(
      SampleFeelingRepository(bundle: FakeBundle(sampleFeelings)),
    );
    notes = FlakyNotes();
    corrections = FlakyCorrections(
      SampleCorrectionRepository(bundle: FakeBundle(sampleCorrections)),
    );
    requests = FlakyRequests(
      SampleRequestRepository(bundle: FakeBundle(sampleRequests)),
    );
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
      noteRepository: notes,
      correctionRepository: corrections,
      requestRepository: requests,
      commonsLookup: (file) async =>
          (file: file, author: 'Une photographe', license: 'CC BY-SA 4.0'),
    );
  });
  tearDown(() => locator.reset());

  /// La taille de l'écran sous la barre d'adresse, et ce qu'en prend le clavier.
  Future<void> turn(WidgetTester tester, Size size, double keyboard) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, Size size, String route) async {
    addTearDown(tester.view.reset);
    await turn(tester, size, 0);
    await tester.pumpWidget(MyApp(key: UniqueKey()));
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(route);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Défile jusqu'à [finder], pas toujours construit, puis le touche.
  Future<void> reach(WidgetTester tester, Finder finder) async {
    // La plus large : les autres sont la photo ou le bouton, sur le côté.
    final lists = find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .hitTestable();
    var scrollable = lists.first;
    for (var i = 1; i < lists.evaluate().length; i++) {
      if (tester.getSize(lists.at(i)).width >
          tester.getSize(scrollable).width) {
        scrollable = lists.at(i);
      }
    }
    await tester.scrollUntilVisible(finder, 60, scrollable: scrollable);
    await tap(tester, finder);
  }

  Future<void> openFeelingForm(WidgetTester tester, Size size) async {
    await open(tester, size, RoutesNames.stone('ruby'));
    final write = find.text('Dire mon ressenti');
    await tester.dragUntilVisible(
      write,
      find.descendant(
        of: find.byType(FeelingsStoneWidget),
        matching: find.byType(CustomScrollView),
      ),
      const Offset(0, -60),
    );
    await tap(tester, write);
  }

  Finder button(String text) => find.widgetWithText(FilledButton, text);
  Finder field(String label) => find.widgetWithText(TextField, label);
  const words = 'Avec tes mots (facultatif)';
  const value = 'Ce qu’il faudrait lire';
  const source = 'Source : l’adresse de la page';
  const link = 'Le lien de la photo';
  const name = 'Nom de la pierre';
  final suggestions = find.descendant(
    of: find.byWidgetPredicate(
      (widget) =>
          widget is ListView && widget.scrollDirection == Axis.horizontal,
    ),
    matching: find.byType(InkWell),
  );

  /// Ce qui se voit de [finder] au-dessus du clavier.
  double seen(WidgetTester tester, Finder finder) {
    // Plus bas dans la liste, pas encore construit.
    if (finder.evaluate().isEmpty) return 0;
    final view = tester.view;
    final area = tester
        .getRect(finder)
        .intersect(
          Rect.fromLTRB(
            0,
            0,
            view.physicalSize.width,
            view.physicalSize.height - view.viewInsets.bottom,
          ),
        );
    return area.height;
  }

  /// Le curseur, à l'écran, dans [of] ou le premier champ.
  Rect caret(WidgetTester tester, [Finder? of]) {
    final text = tester
        .state<EditableTextState>(
          of == null
              ? find.byType(EditableText).first
              : find.descendant(of: of, matching: find.byType(EditableText)),
        )
        .renderEditable;
    return MatrixUtils.transformRect(
      text.getTransformTo(null),
      text.getLocalRectForCaret(text.selection!.extent),
    );
  }

  void expectCaret(WidgetTester tester, Finder of, double left) {
    final place = caret(tester, of);
    expect(place.top, greaterThanOrEqualTo(0));
    expect(place.bottom, lessThanOrEqualTo(left));
  }

  /// Un formulaire ouvert par [action], dans l'onglet [tab] du rubis.
  Future<void> openTab(
    WidgetTester tester,
    Size size,
    String tab,
    String action,
  ) async {
    await open(tester, size, RoutesNames.stone('ruby'));
    await tap(tester, find.widgetWithText(Tab, tab));
    await reach(tester, find.text(action));
  }

  Future<void> dragTo(WidgetTester tester, Finder finder, double bottom) async {
    final across = tester.view.physicalSize.width / 2;
    for (var i = 0; i < 30 && seen(tester, finder) < 40; i++) {
      await tester.dragFrom(Offset(across, bottom - 15), const Offset(0, -60));
      await tester.pumpAndSettle();
    }
    expect(seen(tester, finder), greaterThanOrEqualTo(40));
  }

  for (final (size, keyboard) in const [
    (Size(568, 270), 170.0),
    (Size(740, 300), 190.0),
    (Size(915, 360), 220.0),
  ]) {
    final left = size.height - keyboard;
    final screen = '${size.width.round()} de large, ${left.round()} de haut';

    testWidgets('ressenti ($screen) : le champ et « Publier »', (tester) async {
      await openFeelingForm(tester, size);
      expect(button('Publier').hitTestable(), findsOneWidget);
      expect(find.text('Choisis au moins un mot.'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilterChip, 'Calme'));
      await tester.dragUntilVisible(
        field(words),
        find.byType(ListView).first,
        const Offset(0, -60),
      );
      await tap(tester, field(words));
      await turn(tester, size, keyboard);
      await tester.enterText(field(words), 'Un long texte. ' * 30);
      await tester.pumpAndSettle();

      expect(seen(tester, field(words)), greaterThan(left * 0.7));
      expect(caret(tester).top, greaterThanOrEqualTo(0));
      expect(caret(tester).bottom, lessThanOrEqualTo(left));
      expect(tester.getRect(button('Publier')).bottom, lessThan(left));

      // Le doigt, posé sur le texte, mène au champ suivant.
      await dragTo(tester, field('Pseudo'), left);
      await tester.enterText(field('Pseudo'), 'Essai');
      await tester.pumpAndSettle();
      // Sans défiler.
      await tester.tap(button('Publier'));
      await tester.pumpAndSettle();
      final mine = (await feelings.getFeelings('ruby')).where((f) => f.mine);
      expect(mine.single.words, {FeelingWord.calme});
    });

    testWidgets('note ($screen) : le champ et « Enregistrer »', (tester) async {
      await open(tester, size, RoutesNames.notes);
      await tap(tester, find.text('Nouvelle note'));
      await turn(tester, size, keyboard);
      final note = field('Ta note');
      // Vide, on voit déjà où l'on écrit.
      expect(caret(tester).bottom, lessThanOrEqualTo(left));
      await tester.enterText(
        note,
        [for (var i = 1; i <= 12; i++) 'Ligne $i'].join('\n'),
      );
      await tester.pumpAndSettle();
      expect(seen(tester, note), greaterThan(left * 0.7));
      expect(caret(tester).top, greaterThanOrEqualTo(0));
      expect(caret(tester).bottom, lessThanOrEqualTo(left));

      await dragTo(tester, find.byType(OutlinedButton), left);
      await tester.tap(button('Enregistrer'));
      await tester.pumpAndSettle();
      expect((await notes.getNotes()).single.text, endsWith('Ligne 12'));
    });

    testWidgets('correction ($screen) : les champs et « Publier »', (
      tester,
    ) async {
      await openTab(tester, size, 'Résumé', 'Proposer une correction');
      await tap(tester, find.widgetWithText(ChoiceChip, 'Étymologie'));
      await reach(tester, field(value));
      await turn(tester, size, keyboard);
      await tester.enterText(field(value), 'Un long texte. ' * 20);
      await tester.pumpAndSettle();
      expect(seen(tester, field(value)), greaterThan(left * 0.7));
      expectCaret(tester, field(value), left);

      // Le doigt, posé sur le texte, mène aux champs suivants.
      await dragTo(tester, field(source), left);
      await tester.enterText(
        field(source),
        'https://fr.wikipedia.org/wiki/Rubis',
      );
      await tester.pumpAndSettle();
      expectCaret(tester, field(source), left);
      await dragTo(tester, field('Pseudo'), left);
      await tester.enterText(field('Pseudo'), 'Essai');
      await tester.pumpAndSettle();
      // Sans défiler.
      await tester.tap(button('Publier'));
      await tester.pumpAndSettle();
      final mine = (await corrections.getCorrections('ruby'))
          .where((c) => c.mine);
      expect(mine.single.value, startsWith('Un long texte.'));
    });

    testWidgets('photo ($screen) : le lien, puis « Publier »', (tester) async {
      await openTab(tester, size, 'Photos', 'Proposer une photo');
      await reach(tester, field(link));
      await turn(tester, size, keyboard);
      expect(
        tester.getRect(button('Chercher la photo')).bottom,
        lessThan(left),
      );
      await tester.enterText(
        field(link),
        'https://commons.wikimedia.org/wiki/File:Essai.jpg',
      );
      await tester.pumpAndSettle();
      expectCaret(tester, field(link), left);
      await tester.tap(button('Chercher la photo'));
      await tester.pumpAndSettle();
      // Le clavier se ferme sur la photo trouvée, puis revient avec le pseudo.
      await turn(tester, size, 0);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(button('Chercher la photo'), findsNothing);
      expect(seen(tester, find.byType(CreditedPicture)), greaterThan(40));
      await reach(tester, field('Pseudo'));
      await turn(tester, size, keyboard);
      await tester.enterText(field('Pseudo'), 'Essai');
      await tester.pumpAndSettle();
      expectCaret(tester, field('Pseudo'), left);
      await tester.tap(button('Publier'));
      await tester.pumpAndSettle();
      final mine = (await corrections.getCorrections('ruby'))
          .where((c) => c.mine);
      expect(mine.single.field, StoneField.picture);
    });

    testWidgets('pierre demandée ($screen) : le champ et son bouton', (
      tester,
    ) async {
      await open(tester, size, RoutesNames.requests);
      // Clavier fermé, les demandes des autres se lisent aussi.
      expect(find.byTooltip('Retour').hitTestable(), findsOneWidget);
      await reach(tester, field(name));
      await turn(tester, size, keyboard);
      await tester.enterText(field(name), 'Séraphinite');
      await tester.pumpAndSettle();
      expectCaret(tester, field(name), left);
      final ask = button('Demander cette pierre');
      expect(tester.getRect(ask).bottom, lessThan(left));
      await tester.tap(ask);
      await tester.pumpAndSettle();
      final sent = find.text('« Séraphinite » est demandée, merci.');
      await turn(tester, size, 0);
      expect(sent.hitTestable(), findsOneWidget);
      expect(
        (await requests.getRequests()).map((r) => r.name),
        contains('Séraphinite'),
      );
    });

    testWidgets('choisir une pierre ($screen) : le champ et les pierres', (
      tester,
    ) async {
      await open(tester, size, RoutesNames.notes);
      await tap(tester, find.text('Nouvelle note'));
      await turn(tester, size, keyboard);
      await dragTo(tester, find.byType(OutlinedButton), left);
      await tester.tap(find.byType(OutlinedButton));
      await tester.pumpAndSettle();
      await turn(tester, size, 0);
      await reach(tester, field(name));
      await turn(tester, size, keyboard);
      await tester.enterText(field(name), 'qua');
      await tester.pumpAndSettle();
      expectCaret(tester, field(name), left);
      final stone = find.widgetWithText(ListTile, 'Quartz');
      expect(tester.getRect(stone).bottom, lessThanOrEqualTo(left));
      await tester.tap(stone);
      await tester.pumpAndSettle();
      await turn(tester, size, 0);
      // La note ne reprend pas le clavier (voir `NoteFormView`).
      expect(tester.testTextInput.isVisible, isFalse);
      expect(find.widgetWithText(InputChip, 'Quartz'), findsOneWidget);
    });

    testWidgets('chercher dans ses notes ($screen) : le champ et les notes', (
      tester,
    ) async {
      await notes.save(text: 'Posée au réveil', stoneId: 'emerald');
      await notes.save(text: '${'Loin. ' * 60}Un rêve bleu', stoneId: 'ruby');
      await open(tester, size, RoutesNames.notes);
      // Clavier fermé, tout s'atteint sans défiler.
      expect(find.byTooltip('Retour').hitTestable(), findsOneWidget);
      expect(find.text('Nouvelle note').hitTestable(), findsOneWidget);
      final search = find.byType(TextField);
      await tap(tester, search);
      await turn(tester, size, keyboard);
      await tester.enterText(search, 'reve bleu');
      await tester.pumpAndSettle();
      expectCaret(tester, search, left);
      expect(seen(tester, find.text('1 note trouvée')), greaterThan(10));
      expect(seen(tester, find.byType(NoteCard)), greaterThan(left * 0.5));
      expect(
        tester.getRect(find.byType(NoteCard)).left,
        greaterThan(tester.getRect(search).right),
      );
      await tester.enterText(search, 'introuvable');
      await tester.pumpAndSettle();
      expect(seen(tester, find.text('Aucune note trouvée.')), greaterThan(10));

      // Le doigt fait défiler les notes sans perdre la recherche.
      await tester.enterText(search, 'e');
      await tester.pumpAndSettle();
      final first = tester.getTopLeft(find.byType(NoteCard).first).dy;
      await tester.dragFrom(
        Offset(size.width * 0.75, left - 15),
        const Offset(0, -50),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byType(NoteCard).first).dy,
        lessThan(first),
      );
      expect(find.text('2 notes trouvées'), findsOneWidget);

      // La note touchée s'ouvre, et la recherche reste au retour.
      await tester.enterText(search, 'reve bleu');
      await tester.pumpAndSettle();
      // Reprises du début, même après avoir défilé.
      expect(seen(tester, find.text('1 note trouvée')), greaterThan(10));
      final card = tester.getRect(find.byType(NoteCard));
      await tester.tapAt(Offset(card.center.dx, left - 15));
      await tester.pumpAndSettle();
      await turn(tester, size, 0);
      expect(find.byType(NoteFormView), findsOneWidget);
      await tap(tester, find.byTooltip('Fermer'));
      expect(find.text('1 note trouvée'), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('chercher dans la liste ($screen) : le champ et les '
        'propositions', (tester) async {
      await open(tester, size, RoutesNames.stones);
      await tap(tester, find.byTooltip('Rechercher'));
      await turn(tester, size, keyboard);
      await tester.enterText(find.byType(TextField), 'r');
      await tester.pumpAndSettle();
      expectCaret(tester, find.byType(TextField), left);
      final stones = suggestions.evaluate().length;
      expect(stones, greaterThan(1));
      for (var i = 0; i < stones; i++) {
        expect(
          tester.getRect(suggestions.at(i)).bottom,
          lessThanOrEqualTo(left),
        );
      }
      final ruby = find.descendant(
        of: suggestions,
        matching: find.text('Rubis'),
      );
      await tester.tap(ruby);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      await turn(tester, size, 0);
      expect(find.byType(StoneListItem), findsOneWidget);
    });
  }

  testWidgets('tourner le téléphone garde le texte, le curseur et le clavier', (
    tester,
  ) async {
    const lying = Size(740, 300);
    const upright = Size(360, 640);
    await open(tester, lying, RoutesNames.notes);
    await tap(tester, find.text('Nouvelle note'));
    await turn(tester, lying, 190);
    await tester.enterText(find.byType(TextField), 'Un début de note');
    final state = tester.state(find.byType(EditableText));
    for (final (size, keyboard) in const [(upright, 280.0), (lying, 190.0)]) {
      await turn(tester, size, keyboard);
      expect(tester.state(find.byType(EditableText)), same(state));
      expect(tester.testTextInput.isVisible, isTrue);
      expect(find.text('Un début de note'), findsOneWidget);
      expect(
        find.byType(AppBar),
        size == upright ? findsOneWidget : findsNothing,
      );
    }
    // La croix demande toujours avant de perdre le texte.
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    // La question ferme le clavier.
    expect(tester.testTextInput.isVisible, isFalse);
    await turn(tester, lying, 0);
    await tap(tester, find.text('Quitter'));
    expect(find.byType(NoteFormView), findsNothing);
  });

  for (final (screen, route, opened) in [
    ('la demande', RoutesNames.requests, <String>[]),
    (
      'le choix d\'une pierre',
      RoutesNames.notes,
      ['Nouvelle note', 'Lier à une pierre'],
    ),
  ]) {
    testWidgets('tourner le téléphone garde $screen et le clavier', (
      tester,
    ) async {
      const lying = Size(740, 300);
      const upright = Size(360, 640);
      await open(tester, upright, route);
      for (final text in opened) {
        await tap(tester, find.text(text));
      }
      await tap(tester, field(name));
      await turn(tester, upright, 280);
      await tester.enterText(field(name), 'Rub');
      final editable = find.descendant(
        of: field(name),
        matching: find.byType(EditableText),
      );
      final state = tester.state(editable);
      // Un autre nœud serait un autre champ pour le navigateur : celui de
      // Safari le rend vide.
      final semantics = tester.ensureSemantics();
      await tester.pumpAndSettle();
      final node = tester.getSemantics(editable).id;
      for (final (size, keyboard) in const [(lying, 190.0), (upright, 280.0)]) {
        await turn(tester, size, keyboard);
        expect(tester.getSemantics(editable).id, node);
        expect(tester.state(editable), same(state));
        expect(tester.testTextInput.isVisible, isTrue);
        expect(find.text('Rub'), findsOneWidget);
        expectCaret(tester, field(name), size.height - keyboard);
      }
      semantics.dispose();
    });
  }

  testWidgets('choisir une pierre : les pierres trouvées reprennent du début', (
    tester,
  ) async {
    const size = Size(568, 290);
    await open(tester, size, RoutesNames.notes);
    await tap(tester, find.text('Nouvelle note'));
    await tap(tester, find.text('Lier à une pierre'));
    await tap(tester, field(name));
    await turn(tester, size, 190);
    await tester.drag(find.byType(ListTile).first, const Offset(0, -60));
    await tester.pumpAndSettle();
    await tester.enterText(field(name), 'r');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsAtLeast(2));
    expect(tester.getRect(find.byType(ListTile).first).top, 0);
  });

  testWidgets('tourner le téléphone garde la recherche dans ses notes', (
    tester,
  ) async {
    const lying = Size(740, 300);
    const upright = Size(360, 640);
    await notes.save(text: 'Posée au réveil');
    await notes.save(text: 'Un rêve bleu');
    await open(tester, upright, RoutesNames.notes);
    final search = find.byType(TextField);
    await tap(tester, search);
    await turn(tester, upright, 280);
    await tester.enterText(search, 'bleu');
    final state = tester.state(find.byType(EditableText));
    // Un autre nœud serait un autre champ pour le navigateur : celui de Safari
    // le rend vide.
    final semantics = tester.ensureSemantics();
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.byType(EditableText)).id;
    for (final (size, keyboard) in const [(lying, 190.0), (upright, 280.0)]) {
      await turn(tester, size, keyboard);
      expect(tester.getSemantics(find.byType(EditableText)).id, node);
      expect(tester.state(find.byType(EditableText)), same(state));
      expect(tester.testTextInput.isVisible, isTrue);
      expect(find.text('1 note trouvée'), findsOneWidget);
      expectCaret(tester, search, size.height - keyboard);
      expect(
        find.byType(FloatingActionButton),
        size == upright ? findsOneWidget : findsNothing,
      );
    }
    semantics.dispose();
  });

  testWidgets('couché : sans note, illisibles, puis dans le grimoire', (
    tester,
  ) async {
    const size = Size(568, 270);
    await open(tester, size, RoutesNames.notes);
    expect(find.text('Aucune note pour l’instant.').hitTestable(), findsOne);
    expect(find.byType(TextField), findsNothing);
    notes.working = false;
    await open(tester, size, RoutesNames.notes);
    expect(find.text('Notes illisibles.').hitTestable(), findsOne);
    expect(find.text('Nouvelle note'), findsNothing);
    notes.working = true;
    await tap(tester, find.text('Réessayer'));
    expect(find.text('Nouvelle note'), findsOneWidget);

    // Un onglet : pas de flèche, et la barre d'onglets sous les notes.
    await notes.save(text: 'Posée au réveil');
    await notes.save(text: 'Un rêve bleu');
    await open(tester, size, RoutesNames.stones);
    await tap(tester, find.text('Notes'));
    expect(find.byTooltip('Retour'), findsNothing);
    await tap(tester, find.byType(TextField));
    await turn(tester, size, 170);
    await tester.enterText(find.byType(TextField), 'bleu');
    await tester.pumpAndSettle();
    expectCaret(tester, find.byType(TextField), 100);
    expect(seen(tester, find.byType(NoteCard)), greaterThan(50));
  });

  testWidgets('couché, les flèches choisissent une proposition', (
    tester,
  ) async {
    await open(tester, const Size(568, 270), RoutesNames.stones);
    await tap(tester, find.byTooltip('Rechercher'));
    await tester.enterText(find.byType(TextField), 'r');
    await tester.pumpAndSettle();
    final second = tester
        .widget<Text>(
          find.descendant(of: suggestions.at(1), matching: find.byType(Text)),
        )
        .data!;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      second,
    );
  });

  testWidgets('couché, un échec se lit à côté du bouton', (tester) async {
    await open(tester, const Size(568, 270), RoutesNames.notes);
    await tap(tester, find.text('Nouvelle note'));
    await tester.enterText(find.byType(TextField), 'Une note');
    await tester.pumpAndSettle();
    notes.working = false;
    await tester.tap(button('Enregistrer'));
    await tester.pumpAndSettle();
    final message = find.text('Enregistrement impossible, réessaye.');
    expect(message.hitTestable(), findsOneWidget);
    expect(find.text('Une note'), findsOneWidget);
  });

  testWidgets(
    'couché, un lecteur d\'écran lit la croix, le formulaire, puis le '
    'bouton',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await openFeelingForm(tester, const Size(740, 300));
      final read = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => '${node.label} ${node.tooltip}')
          .toList();
      int at(String text) => read.indexWhere((label) => label.contains(text));
      expect(at('Fermer'), 0);
      expect(at('Rubis'), 1);
      expect(at('Calme'), greaterThan(1));
      expect(at('Publier'), greaterThan(at('Calme')));
      semantics.dispose();
    },
  );
}
