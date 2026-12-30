import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

/// Le tri de la liste et des favoris, à l'écran.
void main() {
  late FlakyFeelings feelings;
  late NetworkStatus network;

  setUp(() {
    useMemoryStore(favorites: ['amethyst', 'ruby']);
    feelings = FlakyFeelings(
      SampleFeelingRepository(bundle: FakeBundle(sampleFeelings)),
    );
    network = NetworkStatus();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
      networkStatus: network,
    );
  });
  tearDown(() => locator.reset());

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openStones(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tap(tester, find.text('Ouvrir le grimoire'));
  }

  Future<void> choose(WidgetTester tester, String order) async {
    await tap(tester, find.byTooltip('Trier et filtrer'));
    await tap(tester, find.widgetWithText(ChoiceChip, order));
  }

  /// La carte la plus haute.
  String first(WidgetTester tester) => tester
      .widget<StoneListItem>(find.byType(StoneListItem).first)
      .stone
      .title;

  testWidgets('la liste : par dureté, depuis le haut, puis par nom', (
    tester,
  ) async {
    await openStones(tester);
    expect(first(tester), 'Améthyste');
    await tester.drag(find.byType(StoneListItem).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await choose(tester, 'Les plus dures');
    await tap(tester, find.text('Voir 5 pierres'));
    expect(first(tester), 'Rubis');
    expect(tester.getTopLeft(find.text('Dureté 9')).dy, lessThan(300));

    await tap(tester, find.widgetWithText(InputChip, 'Tri : les plus dures'));
    expect(first(tester), 'Améthyste');
    expect(find.byType(InputChip), findsNothing);
    expect(find.text('Dureté 7'), findsNothing);
  });

  testWidgets('les favoris : par ressentis, dits par la carte', (tester) async {
    final semantics = tester.ensureSemantics();
    await openStones(tester);
    final before = feelings.trendReads;
    await tap(tester, find.text('Favoris'));
    await choose(tester, 'Les plus ressenties');
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.textContaining('ressentis inventés'),
      ),
      findsOneWidget,
    );
    await tap(tester, find.text('Voir 2 pierres'));
    expect(first(tester), 'Rubis');
    expect(
      find.bySemanticsLabel('Rubis, Une pierre d’exemple, 10 personnes'),
      findsOneWidget,
    );
    expect(find.text('Aucun ressenti'), findsOneWidget);
    // Une seule pour le résumé et pour le tri.
    expect(feelings.trendReads, before + 1);
    semantics.dispose();
  });

  testWidgets('hors connexion : on le dit, et l’ordre ne change pas', (
    tester,
  ) async {
    await openStones(tester);
    feelings
      ..working = false
      ..isSample = false;
    network.value = true;
    await choose(tester, 'Les plus ressenties');
    expect(
      find.text('Tri par ressentis impossible : tu es hors connexion.'),
      findsOneWidget,
    );
    final byName = find.widgetWithText(ChoiceChip, 'Par nom');
    expect(tester.widget<ChoiceChip>(byName).selected, isTrue);

    network.value = false;
    feelings.working = true;
    await tap(tester, find.widgetWithText(ChoiceChip, 'Les plus ressenties'));
    expect(find.textContaining('impossible'), findsNothing);
    await tap(tester, find.text('Voir 5 pierres'));
    expect(first(tester), 'Rubis');
  });
}
