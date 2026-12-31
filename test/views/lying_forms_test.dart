import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/note/note.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/readability.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

/// Un ressenti et une note sur un téléphone couché, clavier ouvert : une
/// centaine de pixels de haut pour le champ et son bouton.
void main() {
  late FlakyFeelings feelings;
  late FlakyNotes notes;

  setUpAll(loadRoboto);

  setUp(() {
    useMemoryStore();
    feelings = FlakyFeelings(
      SampleFeelingRepository(bundle: FakeBundle(sampleFeelings)),
    );
    notes = FlakyNotes();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
      noteRepository: notes,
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

  /// Le curseur, à l'écran.
  Rect caret(WidgetTester tester) {
    final text = tester
        .state<EditableTextState>(find.byType(EditableText).first)
        .renderEditable;
    return MatrixUtils.transformRect(
      text.getTransformTo(null),
      text.getLocalRectForCaret(text.selection!.extent),
    );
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
