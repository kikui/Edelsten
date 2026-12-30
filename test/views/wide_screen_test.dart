import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/repositories/note_repository.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

/// Les écrans sur un ordinateur, et inchangés sur un téléphone.
void main() {
  const computer = Size(1366, 768);

  setUp(() {
    useMemoryStore();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(sampleFeelings),
      ),
      correctionRepository: SampleCorrectionRepository(
        bundle: FakeBundle('[]'),
      ),
    );
  });
  tearDown(() => locator.reset());

  Future<void> open(WidgetTester tester, Size size, String route) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(route);
    await tester.pumpAndSettle();
  }

  /// Combien de pierres sur la première ligne.
  int perRow(WidgetTester tester) {
    final items = find.byType(StoneListItem);
    final top = tester.getTopLeft(items.first).dy;
    return [
      for (var i = 0; i < items.evaluate().length; i++)
        if (tester.getTopLeft(items.at(i)).dy == top) i,
    ].length;
  }

  StoneImage photo(WidgetTester tester) =>
      tester.widget<StoneImage>(find.byType(StoneImage).first);

  for (final (size, expected) in const [
    (Size(390, 844), 1),
    (Size(820, 1180), 1),
    // Les plus grands téléphones couchés : larges, mais bas.
    (Size(960, 450), 1),
    (Size(900, 600), 3),
    (computer, 4),
    (Size(1920, 1080), 5),
  ]) {
    testWidgets('liste : $expected par ligne en ${size.width.round()} sur '
        '${size.height.round()}', (tester) async {
      await open(tester, size, RoutesNames.stones);
      expect(perRow(tester), expected);
    });
  }

  testWidgets('sur un ordinateur, la barre de recherche ne s\'étire pas', (
    tester,
  ) async {
    await open(tester, computer, RoutesNames.stones);
    expect(tester.getSize(find.byType(StoneSearchBar)).width, 640);
    expect(tester.getCenter(find.byType(StoneSearchBar)).dx, 683);
  });

  testWidgets('sur un ordinateur, la photo entière est à côté du texte', (
    tester,
  ) async {
    await open(tester, computer, RoutesNames.stone('ruby'));
    expect(find.byType(SlidingPanel), findsNothing);
    expect(photo(tester).source, 'assets/images/stones/ruby.jpg');
    expect(photo(tester).fit, BoxFit.contain);

    final picture = tester.getRect(find.byType(StoneImage).first);
    final text = tester.getRect(find.byType(TabBarView));
    expect(picture.right, lessThan(text.left));
    expect(picture.width, greaterThan(600));
    expect(picture.height, greaterThan(400));
    // Le nom est sous la photo, pas dessus.
    expect(
      tester.getTopLeft(find.text('Rubis')).dy,
      greaterThanOrEqualTo(picture.bottom),
    );

    await tester.tap(find.byTooltip('Ajouter aux favoris'));
    await tester.tap(find.text('Résumé'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);
    expect(find.text('Al2O3'), findsOneWidget);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byType(SideBySide), findsNothing);
  });

  testWidgets('sur un téléphone, debout ou couché, la fiche reste un panneau '
      'sur la photo', (tester) async {
    for (final size in const [Size(390, 844), Size(960, 450)]) {
      await open(tester, size, RoutesNames.stone('ruby'));
      expect(find.byType(SideBySide), findsNothing);
      expect(photo(tester).fit, BoxFit.cover);
      expect(tester.getRect(find.byType(StoneImage).first), Offset.zero & size);
      expect(
        tester.getSize(find.byType(TabBar)).width,
        size.width,
        reason: '$size',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('changer la taille de la fenêtre garde l\'onglet choisi', (
    tester,
  ) async {
    await open(tester, computer, RoutesNames.stone('ruby'));
    await tester.tap(find.text('Résumé'));
    await tester.pumpAndSettle();
    for (final size in const [Size(500, 768), computer]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Al2O3'), findsOneWidget, reason: '$size');
    }
  });

  testWidgets('un lecteur d\'écran lit la photo et le nom, puis les onglets', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester, computer, RoutesNames.stone('ruby'));
    final read = tester.semantics
        .simulatedAccessibilityTraversal()
        .map((node) => '${node.label} ${node.tooltip}')
        .toList();
    int at(String text) => read.indexWhere((label) => label.contains(text));
    expect(at('Retour'), greaterThanOrEqualTo(0));
    expect(at('Une pierre d’exemple'), greaterThan(at('Retour')));
    expect(at('Résumé'), greaterThan(at('Une pierre d’exemple')));
    semantics.dispose();
  });

  /// Ouvre [route], puis touche chacun de ces textes.
  Future<void> openThen(
    WidgetTester tester,
    Size size,
    String route,
    List<String> taps,
  ) async {
    await open(tester, size, route);
    for (final text in taps) {
      await tester.ensureVisible(find.text(text).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }
  }

  final ruby = RoutesNames.stone('ruby');

  // Un élément qui prend toute la largeur de chaque page, et cette largeur sur
  // un ordinateur, marges retirées.
  for (final (name, route, taps, finder, expected) in [
    ('note', RoutesNames.notes, ['Nouvelle note'], find.byType(TextField), 600),
    (
      'choix d\'une pierre',
      RoutesNames.notes,
      ['Nouvelle note', 'Lier à une pierre'],
      find.byType(TextField),
      600,
    ),
    (
      'ressenti',
      ruby,
      ['Dire mon ressenti'],
      find.byType(TextField).first,
      600,
    ),
    (
      'correction',
      ruby,
      ['Résumé', 'Proposer une correction'],
      find.byType(TextField).first,
      600,
    ),
    (
      'photo',
      ruby,
      ['Photos', 'Proposer une photo'],
      find.byType(TextField),
      600,
    ),
    (
      'sauver ses notes',
      RoutesNames.backup,
      <String>[],
      find.byType(OutlinedButton).first,
      440,
    ),
    (
      'accueil',
      RoutesNames.home,
      <String>[],
      find.byType(ButtonWidget).last,
      440,
    ),
  ]) {
    testWidgets('$name : largeur lisible sur un ordinateur, celle de l\'écran '
        'sur un téléphone', (tester) async {
      await openThen(tester, computer, route, taps);
      expect(tester.getSize(finder).width, expected);
      expect(tester.getCenter(finder).dx, computer.width / 2);
      await tester.pumpWidget(const SizedBox());

      // Assez haut pour que la liste ait construit jusqu'aux champs.
      await openThen(tester, const Size(390, 1600), route, taps);
      expect(tester.getRect(finder).left, 20);
      expect(tester.getRect(finder).right, 370);
    });
  }

  testWidgets('notes et « Mes ressentis » : lisibles sur un ordinateur, '
      'inchangés sur un téléphone, même couché', (tester) async {
    await locator<NoteRepository>().save(text: 'Ma note');
    await locator<FeelingRepository>().publish(
      stoneId: 'ruby',
      author: 'Essai',
      words: {FeelingWord.calme},
    );
    for (final (size, width) in const [
      (computer, 600.0),
      (Size(390, 844), 350.0),
      (Size(960, 450), 920.0),
    ]) {
      for (final (route, finder) in [
        (RoutesNames.notes, find.byType(NoteCard)),
        (RoutesNames.myFeelings, find.byType(FeelingPanel)),
      ]) {
        await open(tester, size, route);
        final box = tester.getRect(finder);
        expect(box.width, width, reason: '$route, $size');
        expect(box.center.dx, size.width / 2, reason: '$route, $size');
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('les filtres choisis commencent sous la barre de recherche', (
    tester,
  ) async {
    for (final (size, left) in const [
      (computer, 383.0),
      (Size(390, 844), 20.0),
    ]) {
      await open(tester, size, RoutesNames.stones);
      await tester.tap(find.byTooltip('Trier et filtrer'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Rouge'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Voir 1 pierre'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(InputChip)).dx, left);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('la molette défile aussi à côté du texte', (tester) async {
    const window = Size(1366, 500);
    for (final route in [
      RoutesNames.home,
      RoutesNames.about,
      RoutesNames.feelings,
    ]) {
      await open(tester, window, route);
      final list = tester
          .stateList<ScrollableState>(find.byType(Scrollable))
          .firstWhere((list) => list.position.maxScrollExtent > 0)
          .position;
      expect(list.pixels, 0);
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      mouse.hover(const Offset(60, 300));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 50)));
      await tester.pumpAndSettle();
      expect(list.pixels, greaterThan(0), reason: route);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
