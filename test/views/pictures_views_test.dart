import 'dart:convert';

import 'package:edelsten/core/commons_file.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/services/commons_lookup.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_corrections.dart';
import '../support/sample_feelings.dart';

const _commons = 'https://commons.wikimedia.org/wiki/File:';

Map<String, Object> _photo(String name, String author, int approvals) => {
  'stone': 'ruby',
  'field': 'picture',
  'value': 'Photographe $name',
  'license': 'CC BY 4.0',
  'source': '$_commons$name.jpg',
  'author': author,
  'date': '2026-05-02',
  'approvals': approvals,
};

void main() {
  late FlakyCorrections corrections;

  /// Ce que répond Commons, par nom de photo ; rien : panne.
  late Map<String, Object> commons;

  /// Ce que la communauté propose, à changer avant d'ouvrir la fiche.
  late FakeBundle proposals;
  String propose(List<Object> pictures) =>
      jsonEncode([...jsonDecode(sampleCorrections) as List, ...pictures]);

  setUp(() {
    useMemoryStore();
    commons = {};
    proposals = FakeBundle(
      propose([_photo('Presque', 'Lune', 2), _photo('Montree', 'Soleil', 3)]),
    );
    corrections = FlakyCorrections(
      SampleCorrectionRepository(bundle: proposals),
    );
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(sampleFeelings),
      ),
      correctionRepository: corrections,
      commonsLookup: (file) async => switch (commons[file.name]) {
        final CommonsPicture picture => picture,
        final PictureProblem problem => throw problem,
        _ => throw StateError('en panne'),
      },
    );
  });
  tearDown(() => locator.reset());

  void offer(String name) => commons[name] = (
    file: CommonsFile.named(name)!,
    author: 'Une photographe',
    license: 'CC BY-SA 4.0',
  );

  Future<void> pump(
    WidgetTester tester,
    Widget home, [
    Size size = const Size(400, 3000),
  ]) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: home));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> open(
    WidgetTester tester,
    String stoneId, [
    Size size = const Size(400, 3000),
  ]) async {
    await pump(tester, StoneView(uuidStone: stoneId), size);
    // En grand texte, les onglets défilent.
    await tester.ensureVisible(find.text('Photos'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Photos'));
  }

  Finder image(String name) => find.byWidgetPredicate(
    (widget) =>
        widget is StoneImage &&
        widget.source == CommonsFile.named('$name.jpg')!.image,
  );

  final search = find.widgetWithText(FilledButton, 'Chercher la photo');
  bool enabled(WidgetTester tester, Finder button) =>
      tester.widget<ButtonStyleButton>(button).onPressed != null;
  Future<void> paste(WidgetTester tester, String link) async {
    await tester.enterText(
      find.widgetWithText(TextField, 'Le lien de la photo'),
      link,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('approuvée, une photo rejoint celles de la fiche', (
    tester,
  ) async {
    await open(tester, 'ruby');
    // Les corrections des données restent dans le résumé.
    expect(find.byType(CorrectionCard), findsNWidgets(2));
    expect(find.text('Selon la communauté (3 approbations)'), findsOneWidget);
    expect(image('Montree'), findsOneWidget);
    expect(
      find.text('Photo : Photographe Montree, CC BY 4.0'),
      findsNWidgets(2),
    );
    // Pas encore approuvée : rien ne se charge avant qu'on le demande.
    expect(image('Presque'), findsNothing);
    await tap(tester, find.text('Voir la photo, pas encore approuvée'));
    expect(image('Presque'), findsOneWidget);
    await tap(tester, find.text('J’approuve (2)'));
    expect(image('Presque'), findsNWidgets(2));

    await tap(tester, find.text('Résumé'));
    expect(find.byType(CorrectionCard), findsNWidgets(2));
    expect(find.textContaining('Photographe'), findsNothing);
    expect(corrections.reads, 1);
  });

  testWidgets('signaler une photo la retire de la fiche', (tester) async {
    await open(tester, 'ruby');
    await tap(tester, find.byTooltip('Signaler cette photo').last);
    expect(find.textContaining('Image choquante'), findsOneWidget);
    await tap(tester, find.text('Signaler'));
    expect(find.text('Photo signalée, merci.'), findsOneWidget);
    expect(image('Montree'), findsNothing);
  });

  testWidgets('proposer une photo par son lien, puis la supprimer', (
    tester,
  ) async {
    await open(tester, 'quartz');
    await tap(tester, find.text('Proposer une photo'));
    expect(enabled(tester, search), isFalse);
    await paste(tester, 'https://boutique.example/quartz.jpg');
    expect(find.textContaining('Pas le lien d’une photo'), findsOneWidget);
    expect(enabled(tester, search), isFalse);

    await paste(tester, '${_commons}Quartz_rose.jpg');
    await tap(tester, search);
    expect(find.textContaining('ne répond pas'), findsOneWidget);
    commons['Quartz_rose.jpg'] = const PictureProblem('Photo trop petite.');
    await tap(tester, search);
    expect(find.text('Photo trop petite.'), findsOneWidget);
    offer('Quartz_rose.jpg');
    await tap(tester, search);
    expect(find.text('Photo : Une photographe, CC BY-SA 4.0'), findsOneWidget);
    // Un autre lien : cette photo n'est plus la bonne.
    await paste(tester, '${_commons}Autre.jpg');
    expect(find.text('Publier'), findsNothing);
    await paste(tester, '${_commons}Quartz_rose.jpg');
    await tap(tester, search);

    final publish = find.widgetWithText(FilledButton, 'Publier');
    expect(enabled(tester, publish), isFalse);
    final pseudo = find.widgetWithText(TextField, 'Pseudo');
    await tester.enterText(pseudo, 'www.example');
    await tester.pumpAndSettle();
    expect(find.text('Pas de lien.'), findsOneWidget);
    expect(enabled(tester, publish), isFalse);
    await tester.enterText(pseudo, 'Essai');
    await tester.pumpAndSettle();
    corrections.working = false;
    await tap(tester, publish);
    expect(find.textContaining('Publication impossible'), findsOneWidget);
    corrections.working = true;
    await tap(tester, publish);

    for (final reopened in [false, true]) {
      if (reopened) await open(tester, 'quartz');
      expect(find.textContaining('Essai (toi)'), findsOneWidget);
      expect(image('Quartz_rose'), findsOneWidget);
      expect(
        enabled(
          tester,
          find.widgetWithText(OutlinedButton, 'Proposer une photo'),
        ),
        isFalse,
      );
    }

    // Aussi dans « Mes ressentis ».
    await pump(tester, const MyFeelingsView());
    expect(image('Quartz_rose'), findsOneWidget);
    await tap(tester, find.byTooltip('Supprimer ma photo'));
    expect(find.text('Supprimer ta photo ?'), findsOneWidget);
    await tap(tester, find.text('Supprimer'));
    expect(await corrections.getMine(), isEmpty);
  });

  testWidgets('une photo déjà proposée ne l\'est pas deux fois', (
    tester,
  ) async {
    await open(tester, 'ruby');
    await tap(tester, find.text('Proposer une photo'));
    offer('Presque.jpg');
    await paste(tester, '${_commons}Presque.jpg');
    await tap(tester, search);
    expect(find.textContaining('déjà proposée'), findsOneWidget);
    // Déjà approuvée : il n'y a plus à l'approuver.
    offer('Montree.jpg');
    await paste(tester, '${_commons}Montree.jpg');
    await tap(tester, search);
    expect(find.textContaining('déjà sur la fiche'), findsOneWidget);
  });

  testWidgets('proposée par deux personnes, une photo se montre une fois', (
    tester,
  ) async {
    proposals.json = propose([
      _photo('Montree', 'Soleil', 3),
      _photo('Montree', 'Étoile', 4),
    ]);
    await open(tester, 'ruby');
    expect(find.text('Montrée sur la fiche.'), findsNWidgets(2));
    expect(image('Montree'), findsOneWidget);
    expect(find.text('Selon la communauté (4 approbations)'), findsOneWidget);
  });

  testWidgets('ma photo approuvée ne se montre pas deux fois', (tester) async {
    Future<void> show(int approvals) async {
      final mine = Correction(
        id: 'mienne$approvals',
        stoneId: 'ruby',
        field: StoneField.picture,
        value: 'Une photographe',
        source: '${_commons}Mienne.jpg',
        license: 'CC0',
        author: 'Essai',
        date: DateTime(2026, 5, 2),
        approvals: approvals,
        mine: true,
      );
      await pump(
        tester,
        Scaffold(body: ProposedPicture(mine, stoneTitle: 'Rubis')),
      );
    }

    await show(2);
    expect(image('Mienne'), findsOneWidget);
    await show(3);
    expect(image('Mienne'), findsNothing);
    await tap(tester, find.text('Voir la photo'));
    expect(image('Mienne'), findsOneWidget);
  });

  testWidgets('une photo du web dit qu\'elle arrive', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              CreditedPicture(
                StonePicture.commons(
                  CommonsFile.named('Lente.jpg')!,
                  author: 'Une photographe',
                  license: 'CC0',
                ),
                stoneTitle: 'Rubis',
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('La photo arrive…'), findsOneWidget);
    await tester.pumpAndSettle();
    // Les tests n'ont pas de réseau.
    expect(find.text('La photo arrive…'), findsNothing);
    expect(find.text('Photo injoignable.'), findsOneWidget);
  });

  testWidgets('propositions illisibles : les photos livrées restent', (
    tester,
  ) async {
    corrections.working = false;
    await open(tester, 'ruby');
    expect(find.text('Photo : Auteur d’exemple, CC0'), findsOneWidget);
    expect(find.text('Photos proposées indisponibles.'), findsOneWidget);
    corrections.working = true;
    await tap(tester, find.text('Réessayer'));
    expect(image('Montree'), findsOneWidget);
  });

  testWidgets('petit téléphone, gros texte, long crédit', (tester) async {
    await corrections.propose(
      stoneId: 'quartz',
      field: StoneField.picture,
      value: 'Mot' * 60,
      source: '$_commons${'a' * 200}.jpg',
      license: 'CC BY-SA 4.0',
      author: 'W' * Feeling.maxAuthorLength,
    );
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const small = Size(320, 568);
    await pump(tester, const MyFeelingsView(), small);
    await tester.scrollUntilVisible(find.text('Tout effacer'), 200);
    expect(tester.takeException(), isNull);
    await corrections.delete((await corrections.getMine()).single);

    await open(tester, 'ruby', small);
    final button = find.text('Proposer une photo');
    await tester.scrollUntilVisible(
      button,
      200,
      scrollable: find
          .descendant(
            of: find.byType(PicturesStoneWidget),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tap(tester, button);
    offer('Belle.jpg');
    await paste(tester, '${_commons}Belle.jpg');
    await tester.scrollUntilVisible(
      search,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(search);
    await tester.pumpAndSettle();
    await tap(tester, search);
    await tester.scrollUntilVisible(
      find.text('Publier'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
