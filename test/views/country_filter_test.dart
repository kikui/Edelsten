import 'dart:convert';

import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/keyboard.dart';

/// Treize pays : un de plus que ce que les filtres montrent d'emblée. Tous ont
/// deux pierres, sauf le Royaume-Uni, connu par la seule Écosse.
const _others = [
  'Afghanistan', 'Brésil', 'Canada', 'Chili', 'Chine', 'France', //
  'Inde', 'Italie', 'Japon', 'Kenya', 'Mexique', 'Pérou',
];

void main() {
  setUp(() {
    useMemoryStore(favorites: ['jasper', 'ruby']);
    Map<String, Object> stone(String id, String title, List<String> from) => {
      'id': id,
      'title': title,
      'countries': from,
    };
    setupLocator(
      stoneRepository: StoneRepository(
        bundle: FakeBundle(
          jsonEncode([
            stone('azurite', 'Azurite', [
              for (final country in _others)
                country == 'Italie' ? 'Sardaigne' : country,
            ]),
            stone('jasper', 'Jaspe', ['Écosse']),
            stone('ruby', 'Rubis', _others),
          ]),
        ),
      ),
    );
  });
  tearDown(() => locator.reset());

  Finder chip(String label) => find.widgetWithText(FilterChip, label);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openStones(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    await tap(tester, find.text('Ouvrir le grimoire'));
  }

  testWidgets('un pays trouve aussi les pierres de ses régions', (
    tester,
  ) async {
    await openStones(tester);
    await tap(tester, find.byTooltip('Trier et filtrer'));
    expect(chip('Sardaigne'), findsNothing);
    await tap(tester, chip('Italie'));
    await tap(tester, find.text('Voir 2 pierres'));
    expect(find.byType(StoneListItem), findsNWidgets(2));
    expect(find.widgetWithText(StoneListItem, 'Jaspe'), findsNothing);

    // La fiche garde la précision.
    await tap(tester, find.widgetWithText(StoneListItem, 'Azurite'));
    await tap(tester, find.text('Résumé'));
    expect(find.textContaining('Sardaigne'), findsOneWidget);
    await tap(tester, find.byTooltip('Retour'));

    await tap(tester, find.widgetWithText(InputChip, 'Italie'));
    expect(find.byType(StoneListItem), findsNWidgets(3));
  });

  testWidgets('les pays moins fréquents viennent à la demande', (tester) async {
    await openStones(tester);
    await tap(tester, find.byTooltip('Trier et filtrer'));
    expect(find.byType(FilterChip), findsNWidgets(12));
    expect(chip('Royaume-Uni'), findsNothing);
    await tap(tester, find.text('Voir les 13 pays'));
    await tap(tester, chip('Royaume-Uni'));
    expect(find.text('Voir 1 pierre'), findsOneWidget);

    // Choisi, il reste visible, liste réduite ou filtres rouverts.
    await tap(tester, find.text('Moins de pays'));
    expect(chip('Royaume-Uni'), findsOneWidget);
    await tap(tester, find.text('Voir 1 pierre'));
    await tap(tester, find.byTooltip('Trier et filtrer'));
    expect(tester.widget<FilterChip>(chip('Royaume-Uni')).selected, isTrue);
    // Retiré, il ne disparaît pas sous le doigt.
    await tap(tester, chip('Royaume-Uni'));
    expect(chip('Royaume-Uni'), findsOneWidget);
    expect(find.text('Voir 3 pierres'), findsOneWidget);
  });

  testWidgets('les favoris ont leurs propres pays', (tester) async {
    await openStones(tester);
    await tap(tester, find.text('Favoris'));
    await tap(tester, find.byTooltip('Trier et filtrer'));
    await tap(tester, find.text('Voir les 13 pays'));
    await tap(tester, chip('Royaume-Uni'));
    await tap(tester, find.text('Voir 1 pierre'));
    expect(find.widgetWithText(StoneListItem, 'Jaspe'), findsOneWidget);
    expect(find.byType(StoneListItem), findsOneWidget);
  });

  testWidgets('au clavier, les pays ajoutés viennent après le bouton', (
    tester,
  ) async {
    await openStones(tester);
    await tap(tester, find.byTooltip('Trier et filtrer'));
    await tabTo(tester, find.widgetWithText(TextButton, 'Voir les 13 pays'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(isChosen(find.widgetWithText(TextButton, 'Moins de pays')), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(isChosen(chip('Afghanistan')), isTrue);
  });
}
