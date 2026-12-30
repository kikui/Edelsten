import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

/// La liste et la fiche sur un écran d'ordinateur, et inchangées sur un téléphone.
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
}
