import 'dart:convert';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/keyboard.dart';

/// D'une fiche aux pierres du même pays, de la même famille ou couleur.
void main() {
  setUp(() {
    useMemoryStore();
    Map<String, Object> stone(
      String id,
      String title, {
      required List<String> colors,
      required String group,
      required List<String> from,
    }) => {
      'id': id,
      'title': title,
      'colors': colors,
      'group': group,
      'countries': from,
    };
    setupLocator(
      stoneRepository: StoneRepository(
        bundle: FakeBundle(
          jsonEncode([
            stone(
              'azurite',
              'Azurite',
              colors: ['bleu'],
              group: 'Carbonates',
              from: ['Sardaigne', 'Corée du Sud', 'Chili'],
            ),
            stone(
              'jasper',
              'Jaspe',
              colors: ['rouge', 'bleu'],
              group: 'Matières organiques',
              from: ['Italie', 'Corée du Sud'],
            ),
            stone(
              'ruby',
              'Rubis',
              colors: ['rouge'],
              group: 'Matières organiques',
              from: ['Inde'],
            ),
          ]),
        ),
      ),
      feelingRepository: SampleFeelingRepository(bundle: FakeBundle('{}')),
      correctionRepository: SampleCorrectionRepository(
        bundle: FakeBundle('[]'),
      ),
    );
  });
  tearDown(() => locator.reset());

  Future<void> openAt(WidgetTester tester, String address) async {
    tester.view.physicalSize = const Size(400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.defaultRouteNameTestValue = address;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openOverview(WidgetTester tester, String id) async {
    await openAt(tester, RoutesNames.stone(id));
    await tap(tester, find.text('Résumé'));
  }

  Finder link(String label) => find.widgetWithText(SimilarLink, label);
  Finder card(String title) => find.widgetWithText(StoneListItem, title);
  Finder chip(String label) => find.widgetWithText(InputChip, label);

  String? address(WidgetTester tester, Type view) =>
      ModalRoute.of(tester.element(find.byType(view)))?.settings.name;

  String opened(WidgetTester tester) =>
      tester.widget<StoneView>(find.byType(StoneView)).uuidStone;

  test('une adresse garde les filtres, et rien d\'autre ne passe', () {
    final filters = StoneFilters(
      colors: [StoneColor.rouge],
      families: ['Éléments natifs'],
      countries: ['Corée du Sud', 'Sardaigne'],
    );
    final read = RoutesNames.filtersOf(RoutesNames.stonesWith(filters))!;
    expect(read.colors, {StoneColor.rouge});
    expect(read.families, {'Éléments natifs'});
    expect(read.countries, {'Corée du Sud', 'Italie'});

    for (final address in [
      '/stones',
      '/stones?source=message',
      '/stones?couleur=fluo',
      '/stones?pays=%E9',
    ]) {
      expect(RoutesNames.filtersOf(address)?.count, 0, reason: address);
    }
    for (final address in [null, '/', '/stones/ruby?pays=Inde', '/notes']) {
      expect(RoutesNames.filtersOf(address), isNull, reason: '$address');
    }
  });

  testWidgets('un pays ouvre ses pierres, une région celles de son pays', (
    tester,
  ) async {
    await openOverview(tester, 'azurite');
    await tap(tester, link('Sardaigne'));
    expect(chip('Italie'), findsOneWidget);
    expect(card('Azurite'), findsOneWidget);
    expect(card('Jaspe'), findsOneWidget);
    expect(card('Rubis'), findsNothing);
    expect(address(tester, StonesListView), '/stones?pays=Italie');

    // « Retour » ramène à la fiche, à l'onglet d'où l'on vient.
    await tap(tester, find.byTooltip('Retour'));
    expect(opened(tester), 'azurite');
    expect(link('Sardaigne'), findsOneWidget);
  });

  testWidgets('une couleur, puis la famille', (tester) async {
    await openOverview(tester, 'jasper');
    await tap(tester, link('Bleu'));
    expect(chip('Bleu'), findsOneWidget);
    expect(card('Azurite'), findsOneWidget);
    expect(card('Rubis'), findsNothing);
    await tap(tester, find.byTooltip('Retour'));

    await tap(tester, link('Matières organiques'));
    expect(chip('Matières organiques'), findsOneWidget);
    expect(card('Azurite'), findsNothing);
    expect(card('Rubis'), findsOneWidget);
    // Le filtre se retire comme dans le grimoire.
    await tap(tester, chip('Matières organiques'));
    expect(find.byType(StoneListItem), findsNWidgets(3));
  });

  testWidgets('ce que la pierre est seule à avoir n\'ouvre rien', (
    tester,
  ) async {
    await openOverview(tester, 'azurite');
    expect(find.text('Chili'), findsOneWidget);
    expect(link('Chili'), findsNothing);
    expect(find.text('Carbonates'), findsOneWidget);
    expect(link('Carbonates'), findsNothing);
    expect(link('Corée du Sud'), findsOneWidget);
  });

  testWidgets('de pierre en pierre, sans jamais rouvrir la même fiche', (
    tester,
  ) async {
    await openOverview(tester, 'ruby');
    await tap(tester, link('Rouge'));
    await tap(tester, card('Jaspe'));
    expect(opened(tester), 'jasper');
    await tap(tester, find.text('Résumé'));
    await tap(tester, link('Rouge'));
    await tap(tester, card('Rubis'));
    // La première fiche, et sous elle le grimoire, pas les listes d'avant.
    expect(opened(tester), 'ruby');
    await tap(tester, find.byTooltip('Retour'));
    expect(find.byType(StonesView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la liste filtrée se recharge par son adresse', (tester) async {
    await openAt(
      tester,
      RoutesNames.stonesWith(StoneFilters(countries: ['Corée du Sud'])),
    );
    expect(chip('Corée du Sud'), findsOneWidget);
    expect(find.byType(StoneListItem), findsNWidgets(2));
    await tap(tester, card('Jaspe'));
    expect(opened(tester), 'jasper');
  });

  testWidgets('l\'adresse tapée appli ouverte aussi', (tester) async {
    await openAt(tester, '/');
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        const MethodCall('pushRouteInformation', {
          'location': '/stones?pays=Cor%C3%A9e+du+Sud',
        }),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(chip('Corée du Sud'), findsOneWidget);
  });

  testWidgets('au clavier et au lecteur d\'écran, c\'est un bouton', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openOverview(tester, 'jasper');
    final node = tester.getSemantics(link('Italie')).getSemanticsData();
    expect(node.label, 'Italie');
    expect(node.hint, 'Voir les pierres du même pays');
    expect(node.flagsCollection.isButton, isTrue);
    expect(
      tester.getSemantics(link('Matières organiques')).getSemanticsData().label,
      'Famille\nMatières organiques',
    );
    await tabTo(tester, link('Italie'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(card('Azurite'), findsOneWidget);
    semantics.dispose();
  });
}
