import 'dart:convert';

import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';

void main() {
  setUp(() {
    useMemoryStore();
    List<Map<String, Object>> said(List<String> words, int votes) => [
      {'author': 'A', 'words': words, 'date': '2026-05-02', 'votes': votes},
    ];
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(
          jsonEncode({
            'ruby': said(['energie', 'courage'], 7),
            'quartz': said(['energie', 'courage', 'joie'], 3),
            'emerald': said(['calme'], 5),
          }),
        ),
      ),
    );
  });
  tearDown(() => locator.reset());

  Future<void> openAt(WidgetTester tester, String address, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.defaultRouteNameTestValue = address;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
  }

  Future<void> openClose(WidgetTester tester) async {
    await tester.dragUntilVisible(
      find.byType(CloseStoneCard),
      find.descendant(
        of: find.byType(FeelingsStoneWidget),
        matching: find.byType(CustomScrollView),
      ),
      const Offset(0, -60),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CloseStoneCard));
    await tester.pumpAndSettle();
  }

  String opened(WidgetTester tester) =>
      tester.widget<StoneView>(find.byType(StoneView)).uuidStone;

  testWidgets('la fiche montre les pierres proches et ce qu\'elles partagent', (
    tester,
  ) async {
    await openAt(tester, '/stones/ruby', const Size(400, 1100));
    expect(find.text('Pierres au ressenti proche'), findsOneWidget);
    expect(find.text('En commun : Énergie, Courage'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CloseStoneCard),
        matching: find.text('Quartz'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('aucune pierre proche : pas de titre vide', (tester) async {
    await openAt(tester, '/stones/emerald', const Size(400, 1100));
    expect(find.byType(FeelingCard), findsOneWidget);
    expect(find.text('Pierres au ressenti proche'), findsNothing);
  });

  testWidgets('d\'une pierre à l\'autre, sans jamais rouvrir la même', (
    tester,
  ) async {
    await openAt(tester, '/stones/ruby', const Size(320, 568));
    await openClose(tester);
    expect(opened(tester), 'quartz');
    final route = ModalRoute.of(tester.element(find.byType(StoneView)));
    expect(route?.settings.name, '/stones/quartz');

    // « Retour » ramène à la pierre d'avant.
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(opened(tester), 'ruby');

    // La pierre d'avant est proche aussi : on y revient, sa fiche dessous.
    await openClose(tester);
    await openClose(tester);
    expect(opened(tester), 'ruby');
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.byType(StoneView), findsNothing);
    expect(find.byType(StonesView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
