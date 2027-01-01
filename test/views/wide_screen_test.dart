import 'dart:convert';
import 'dart:io';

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
    // Des téléphones couchés, du plus petit au plus grand : larges, mais bas.
    (Size(568, 320), 2),
    (Size(740, 360), 3),
    (Size(960, 450), 3),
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

  /// Les pierres entières à l'écran.
  int whole(WidgetTester tester) {
    final list = tester.getRect(find.byType(StonesListViewWidget));
    final items = find.byType(StoneListItem);
    return [
      for (var i = 0; i < items.evaluate().length; i++)
        if (tester.getRect(items.at(i)) case final item
            when item.top >= list.top && item.bottom <= list.bottom)
          i,
    ].length;
  }

  testWidgets('sur un téléphone couché, une ligne entière de pierres au moins, '
      'sans rien couper', (tester) async {
    for (final (size, expected) in const [
      (Size(568, 320), 2),
      (Size(740, 360), 3),
      (Size(960, 450), 3),
    ]) {
      await open(tester, size, RoutesNames.stones);
      expect(whole(tester), greaterThanOrEqualTo(expected), reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('sur un téléphone couché, l\'encoche ne cache aucune pierre', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(left: 47, right: 47);
    await open(tester, const Size(844, 390), RoutesNames.stones);
    final items = find.byType(StoneListItem);
    expect(tester.getRect(items.first).left, 67);
    expect(tester.getRect(items.at(2)).right, closeTo(844 - 67, 0.01));
  });

  testWidgets('tourner le téléphone garde en haut la même pierre', (
    tester,
  ) async {
    await locator.reset();
    // Assez de pierres pour défiler loin : le vrai catalogue.
    setupLocator();
    const upright = Size(390, 844);
    const lying = Size(844, 390);
    await open(tester, upright, RoutesNames.stones);
    ScrollPosition list() => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(StonesListViewWidget),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    String first() {
      final top = tester.getTopLeft(find.byType(StonesListViewWidget)).dy;
      return tester
          .widgetList<StoneListItem>(find.byType(StoneListItem))
          .firstWhere(
            (item) => tester.getBottomLeft(find.byWidget(item)).dy > top,
          )
          .stone
          .id;
    }

    Future<void> turn(Size size) async {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // La 31e, au début d'une ligne dans les deux sens.
    list().jumpTo(30 * 200 + 50);
    await tester.pumpAndSettle();
    final stone = first();
    for (final size in const [lying, upright, lying, upright]) {
      await turn(size);
      expect(first(), stone, reason: '$size');
    }

    // Tout en bas, on y reste sans dépasser ; tout en haut aussi.
    list().jumpTo(list().maxScrollExtent);
    await turn(lying);
    expect(list().pixels, lessThanOrEqualTo(list().maxScrollExtent));
    expect(list().pixels, greaterThan(list().maxScrollExtent - 800));
    list().jumpTo(0);
    await turn(upright);
    expect(list().pixels, 0);
  });

  group('favoris', () {
    late List<String> ids;

    /// Assez de favoris pour défiler loin : le vrai catalogue.
    Future<void> openFavorites(
      WidgetTester tester,
      Size size, {
      int count = 40,
    }) async {
      await locator.reset();
      final all = jsonDecode(
        File('assets/data/stones.json').readAsStringSync(),
      ) as List;
      ids = [for (final stone in all.take(count)) stone['id'] as String];
      useMemoryStore(favorites: ids);
      setupLocator();
      await open(tester, size, RoutesNames.stones);
      await tester.tap(find.text('Favoris'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    ScrollPosition page(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(StonesGridViewWidget),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    /// Les cartes à l'écran, même en partie.
    List<(String, Rect)> cards(WidgetTester tester) {
      final area = tester.getRect(find.byType(StonesGridViewWidget));
      return [
        for (final element in find.byType(StoneListItem).evaluate())
          if (tester.getRect(find.byWidget(element.widget)) case final rect
              when rect.bottom > area.top + 0.5 && rect.top < area.bottom - 0.5)
            ((element.widget as StoneListItem).stone.id, rect),
      ];
    }

    Future<void> turn(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    for (final (size, columns) in const [
      (Size(568, 320), 2),
      (Size(740, 360), 3),
      (Size(844, 390), 3),
      (Size(960, 450), 3),
    ]) {
      testWidgets(
        'couché en ${size.width.round()} sur ${size.height.round()} : '
        'une ligne entière dès l\'ouverture, comme dans la liste',
        (tester) async {
          await openFavorites(tester, size);
          final area = tester.getRect(find.byType(StonesGridViewWidget));
          final whole = cards(tester)
              .where((card) => card.$2.bottom <= area.bottom);
          expect(whole.length, greaterThanOrEqualTo(columns));
          final card = tester.getSize(find.byType(StoneListItem).first);
          await tester.tap(find.text('Pierres'));
          await tester.pumpAndSettle();
          expect(tester.getSize(find.byType(StoneListItem).first), card);
        },
      );
    }

    // Les mêmes cartes carrées qu'avant : la largeur, marge du bas comprise.
    for (final (size, columns, side) in const [
      (Size(320, 568), 1, 280.0),
      (Size(390, 844), 2, 165.0),
      (Size(820, 1180), 3, 740 / 3),
      (Size(900, 600), 3, 820 / 3),
      (computer, 5, (1326 - 80) / 5),
    ]) {
      testWidgets('ailleurs, en ${size.width.round()} sur '
          '${size.height.round()} : des cartes carrées, sous le résumé', (
        tester,
      ) async {
        await openFavorites(tester, size, count: 6);
        final summary = tester.getRect(find.byType(FavoritesSummary));
        expect(summary.top, lessThan(120));
        page(tester).jumpTo(summary.height);
        await tester.pumpAndSettle();
        final first = tester.getRect(find.byType(StoneListItem).first);
        expect(first.width, closeTo(side, 0.01));
        expect(first.height, closeTo(side, 0.01));
        expect(perRow(tester), columns);
      });
    }

    testWidgets('couché, le résumé est sous les pierres', (tester) async {
      await openFavorites(tester, const Size(740, 360), count: 6);
      expect(find.byType(FavoritesSummary).hitTestable(), findsNothing);
      // Les deux lignes de pierres, puis lui.
      page(tester).jumpTo(200);
      await tester.pumpAndSettle();
      expect(find.text('Ce qui revient dans tes favoris'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(FavoritesSummary)).dy,
        greaterThanOrEqualTo(cards(tester).last.$2.bottom),
      );
    });

    testWidgets('couché, rien sous l\'encoche', (tester) async {
      tester.view.padding = const FakeViewPadding(left: 47, right: 47);
      await openFavorites(tester, const Size(844, 390), count: 6);
      final shown = cards(tester);
      expect(shown.first.$2.left, 67);
      expect(shown[2].$2.right, closeTo(844 - 67, 0.01));
    });

    testWidgets('tourner le téléphone garde le même favori en haut, autant de '
        'fois qu\'on veut', (tester) async {
      const upright = Size(390, 844);
      const lying = Size(844, 390);
      await openFavorites(tester, upright);
      // Le résumé, plus haut, ne compte pas dans la place des pierres.
      final summary = tester.getSize(find.byType(FavoritesSummary)).height;
      page(tester).jumpTo(summary + 5 * 165 + 30);
      await tester.pumpAndSettle();
      final stone = cards(tester).first.$1;
      expect(stone, ids[10]);
      final area = find.byType(StonesGridViewWidget);
      for (var i = 0; i < 4; i++) {
        await turn(tester, lying);
        final shown = cards(tester);
        // Sur la première ligne, entière.
        expect(shown.take(3).map((card) => card.$1), contains(stone));
        expect(shown.first.$2.top, closeTo(tester.getRect(area).top, 0.5));
        await turn(tester, upright);
        expect(cards(tester).first.$1, stone, reason: 'tour $i');
      }
    });

    testWidgets('tout en haut ou tout en bas, on y reste en tournant', (
      tester,
    ) async {
      const upright = Size(390, 844);
      const lying = Size(844, 390);
      await openFavorites(tester, upright);
      await turn(tester, lying);
      expect(page(tester).pixels, 0);
      expect(cards(tester).first.$1, ids.first);
      await turn(tester, upright);
      expect(page(tester).pixels, 0);
      expect(find.byType(FavoritesSummary).hitTestable(), findsOneWidget);

      page(tester).jumpTo(page(tester).maxScrollExtent);
      await tester.pumpAndSettle();
      final stone = cards(tester).first.$1;
      await turn(tester, lying);
      expect(cards(tester).take(3).map((card) => card.$1), contains(stone));
      // En bas, couché, c'est le résumé : redressé, la dernière pierre.
      page(tester).jumpTo(page(tester).maxScrollExtent);
      await turn(tester, upright);
      expect(
        page(tester).pixels,
        lessThanOrEqualTo(page(tester).maxScrollExtent),
      );
      expect(cards(tester).last.$1, ids.last);
    });
  });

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

  testWidgets('sur un téléphone ou une tablette debout, la fiche reste un '
      'panneau sur la photo', (tester) async {
    for (final size in const [Size(390, 844), Size(820, 1180)]) {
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

  // Du plus petit iPhone couché à un grand Android, et la barre d'adresse d'un
  // navigateur, qui prend encore de la hauteur.
  for (final size in const [
    Size(568, 320),
    Size(667, 280),
    Size(740, 360),
    Size(960, 450),
  ]) {
    testWidgets('téléphone couché, ${size.width.round()} sur '
        '${size.height.round()} : la photo à gauche, le texte sur toute la '
        'hauteur', (tester) async {
      await open(tester, size, RoutesNames.stone('ruby'));
      expect(tester.takeException(), isNull);
      expect(find.byType(SlidingPanel), findsNothing);
      expect(photo(tester).fit, BoxFit.cover);
      final picture = tester.getRect(find.byType(StoneImage).first);
      final text = tester.getRect(find.byType(TabBarView));
      expect(picture.topLeft, Offset.zero);
      expect(picture.height, size.height);
      expect(text.left, picture.right);
      expect(text.right, size.width);
      expect(text.width, greaterThan(picture.width));
      expect(text.height, greaterThanOrEqualTo(size.height - 50));
      // Le nom et les boutons restent sur la photo.
      for (final finder in [
        find.text('Rubis').first,
        find.byTooltip('Retour'),
        find.byTooltip('Ajouter aux favoris'),
      ]) {
        final box = tester.getRect(finder);
        expect(picture.intersect(box), box, reason: '$finder');
      }
      await tester.tap(find.text('Résumé'));
      await tester.pumpAndSettle();
      expect(find.text('Al2O3'), findsOneWidget);
    });
  }

  testWidgets('téléphone couché : rien sous l\'encoche, d\'un côté ou de '
      'l\'autre', (tester) async {
    addTearDown(tester.view.reset);
    for (final (left, right) in const [(47.0, 0.0), (0.0, 47.0)]) {
      tester.view.padding = FakeViewPadding(
        left: left,
        right: right,
        bottom: 21,
      );
      await open(tester, const Size(667, 375), RoutesNames.stone('ruby'));
      expect(tester.takeException(), isNull);
      // La photo va jusqu'au bord, pas ce qui se lit ou se touche.
      final picture = tester.getRect(find.byType(StoneImage).first);
      expect(picture.topLeft, Offset.zero);
      expect(
        tester.getTopLeft(find.byTooltip('Retour')).dx,
        greaterThanOrEqualTo(left),
      );
      expect(
        tester.getTopLeft(find.text('Rubis').first).dx,
        greaterThanOrEqualTo(left),
      );
      expect(
        tester.getRect(find.byTooltip('Ajouter aux favoris')).right,
        lessThanOrEqualTo(picture.right),
      );
      final text = tester.getRect(find.byType(TabBarView));
      expect(text.left, picture.right);
      expect(text.right, 667 - right);
      expect(text.bottom, 375 - 21);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('coucher puis redresser le téléphone garde l\'onglet et '
      'l\'endroit lu', (tester) async {
    await open(tester, const Size(360, 740), RoutesNames.stone('ruby'));
    await tester.tap(find.text('Résumé'));
    await tester.pumpAndSettle();
    ScrollPosition reading() => tester
        .stateList<ScrollableState>(
          find.descendant(
            of: find.byType(OverviewStoneWidget),
            matching: find.byType(Scrollable),
          ),
        )
        .first
        .position;
    reading().jumpTo(120);
    await tester.pumpAndSettle();
    final sheet = tester.state(find.byType(TabBarView));
    for (final size in const [Size(740, 360), Size(360, 740)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(reading().pixels, 120, reason: '$size');
      expect(tester.state(find.byType(TabBarView)), same(sheet));
    }
  });

  // Flutter vise une place en pixels : l'écran rétréci pendant le glissement,
  // la même place tombe un onglet plus loin.
  for (final (name, sizes) in const [
    ('un téléphone couché rétrécit', [Size(740, 360), Size(568, 260)]),
    ('un téléphone debout rétrécit', [Size(430, 740), Size(320, 740)]),
    ('la fenêtre rétrécit', [Size(1600, 900), Size(900, 900)]),
    ('la fenêtre s\'élargit', [Size(900, 900), Size(1600, 900)]),
    ('le téléphone se couche', [Size(360, 740), Size(740, 360)]),
    ('le téléphone se redresse', [Size(740, 360), Size(360, 740)]),
  ]) {
    testWidgets('$name pendant qu\'un onglet glisse : l\'onglet touché reste '
        'choisi', (tester) async {
      await open(tester, sizes.first, RoutesNames.stone('ruby'));
      // Un onglet voisin et un plus loin : Flutter ne les fait pas glisser
      // de la même façon.
      for (final (tab, index) in const [
        ('Histoires', 2),
        ('Photos', 3),
        ('Résumé', 1),
      ]) {
        tester.view.physicalSize = sizes.first;
        await tester.pumpAndSettle();
        await tester.tap(find.text(tab));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        tester.view.physicalSize = sizes.last;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final shown = find.byType(TabBarView);
        final controller = DefaultTabController.of(tester.element(shown));
        expect(controller.index, index, reason: tab);
        expect(controller.offset, 0, reason: tab);
        final pages = tester.widget<PageView>(
          find.descendant(of: shown, matching: find.byType(PageView)),
        );
        expect(pages.controller!.page, index, reason: tab);
      }
    });
  }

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
      'inchangés sur un téléphone, sauf les notes, couché', (tester) async {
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
        if (route == RoutesNames.notes && size.height < 500) {
          // À côté du champ : voir `lying_forms_test.dart`.
          expect(box.left, greaterThan(size.width * 0.4));
          expect(box.right, size.width - 8);
        } else {
          expect(box.width, width, reason: '$route, $size');
          expect(box.center.dx, size.width / 2, reason: '$route, $size');
        }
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
