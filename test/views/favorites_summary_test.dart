import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

/// Ce qui revient parmi les favoris, à l'écran.
void main() {
  late FlakyFeelings feelings;
  late NetworkStatus network;

  setUp(() {
    useMemoryStore(favorites: ['amethyst', 'emerald', 'ruby']);
    feelings = FlakyFeelings(
      SampleFeelingRepository(bundle: FakeBundle(sampleRecurring)),
    );
    network = NetworkStatus();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: feelings,
      networkStatus: network,
    );
  });
  tearDown(() => locator.reset());

  const title = 'Ce qui revient dans tes favoris';

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Rend le nombre de lectures des tendances que l'onglet a demandées.
  Future<int> openFavorites(
    WidgetTester tester, {
    void Function()? before,
    double height = 900,
  }) async {
    tester.view.physicalSize = Size(400, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tap(tester, find.text('Ouvrir le grimoire'));
    before?.call();
    final reads = feelings.trendReads;
    await tap(tester, find.text('Favoris'));
    return feelings.trendReads - reads;
  }

  testWidgets('les mots et les chakras qui reviennent, en une lecture', (
    tester,
  ) async {
    expect(await openFavorites(tester), 1);
    expect(find.text(title), findsOneWidget);
    expect(find.text('Calme · 3 pierres'), findsOneWidget);
    expect(find.text('Courage · 2 pierres'), findsOneWidget);
    expect(find.text('Cœur · 2 pierres'), findsOneWidget);
    expect(find.textContaining('Sommeil'), findsNothing);
    expect(find.textContaining('ressentis inventés'), findsOneWidget);
    // Les pierres restent à portée.
    expect(find.byType(StoneListItem), findsWidgets);
  });

  testWidgets('un favori retiré se décompte, sans relire', (tester) async {
    await openFavorites(tester);
    final reads = feelings.trendReads;
    await tap(tester, find.byTooltip('Retirer des favoris').first);
    expect(find.text('Calme · 2 pierres'), findsOneWidget);
    expect(find.text('Courage · 2 pierres'), findsOneWidget);
    expect(find.textContaining('Cœur'), findsNothing);

    // Il n'en reste qu'un : rien ne peut revenir.
    await tap(tester, find.byTooltip('Retirer des favoris').first);
    expect(find.text(title), findsNothing);
    expect(feelings.trendReads, reads);
  });

  testWidgets('au retour d’une fiche, mon vote compte', (tester) async {
    // Assez haut pour le deuxième ressenti de la fiche, sous les tendances.
    await openFavorites(tester, height: 2000);
    await tap(tester, find.byType(StoneListItem).at(1));
    await tap(tester, find.text('Pareil pour moi (0)'));
    final reads = feelings.trendReads;
    await tap(tester, find.byTooltip('Retour'));
    expect(find.text('Sommeil · 2 pierres'), findsOneWidget);
    expect(feelings.trendReads, reads);
  });

  testWidgets('une recherche ou un filtre laisse la place aux pierres', (
    tester,
  ) async {
    await openFavorites(tester);
    await tap(tester, find.byTooltip('Rechercher'));
    expect(find.text(title), findsNothing);
    await tap(tester, find.byTooltip('Fermer la recherche'));
    expect(find.text(title), findsOneWidget);

    await tap(tester, find.byTooltip('Trier et filtrer'));
    await tap(tester, find.widgetWithText(FilterChip, 'Rouge'));
    await tap(tester, find.text('Voir 1 pierre'));
    expect(find.text(title), findsNothing);
  });

  testWidgets('avec un seul favori, rien n’est lu ni montré', (tester) async {
    await locator<UserRepository>().saveFavorites({'ruby'});
    expect(await openFavorites(tester), 0);
    expect(find.text(title), findsNothing);
    expect(find.byType(StoneListItem), findsOneWidget);
  });

  testWidgets('rien en commun : on le dit', (tester) async {
    await locator<UserRepository>().saveFavorites({'obsidian', 'ruby'});
    await openFavorites(tester);
    expect(
      find.text('Aucun ressenti ne revient encore d’un favori à l’autre.'),
      findsOneWidget,
    );
  });

  testWidgets('hors connexion : les pierres restent, puis tout se relit', (
    tester,
  ) async {
    await openFavorites(
      tester,
      before: () {
        feelings
          ..working = false
          ..isSample = false;
        network.value = true;
      },
    );
    expect(
      find.text('Ressentis indisponibles : tu es hors connexion.'),
      findsOneWidget,
    );
    expect(find.byType(StoneListItem), findsWidgets);

    feelings.working = true;
    network.value = false;
    await tester.pumpAndSettle();
    expect(find.text('Calme · 3 pierres'), findsOneWidget);
    expect(find.textContaining('indisponibles'), findsNothing);
  });
}
