import 'dart:convert';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/about/about.dart';
import 'package:edelsten/views/backup/backup.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

void main() {
  late FakeBackupFiles files;
  late FlakyNotes notes;

  /// Un appareil neuf, avec ses propres données.
  Future<void> newDevice({List<String>? favorites}) async {
    await locator.reset();
    useMemoryStore(favorites: favorites);
    notes = FlakyNotes();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(sampleFeelings),
      ),
      noteRepository: notes,
      backupFiles: files,
    );
  }

  setUp(() => files = FakeBackupFiles());
  tearDown(() => locator.reset());

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> start(
    WidgetTester tester, {
    String route = RoutesNames.home,
    Size size = const Size(400, 900),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher
      ..textScaleFactorTestValue = textScale
      ..defaultRouteNameTestValue = route;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(MyApp(key: UniqueKey()));
    await tester.pumpAndSettle();
  }

  final save = find.text('Sauver dans un fichier');
  final restore = find.text('Reprendre un fichier');

  testWidgets('d\'un appareil à l\'autre, par l\'onglet Notes', (tester) async {
    await newDevice(favorites: ['ruby']);
    await notes.save(text: 'Portée au réveil.', stoneId: 'ruby');
    await start(tester);
    await tap(tester, find.text('Ouvrir le grimoire'));
    await tap(tester, find.text('Notes'));
    await tap(tester, find.text('Les sauver ou les reprendre'));
    expect(find.textContaining('1 note et 1 favori'), findsOneWidget);
    await tap(tester, save);
    expect(files.name, matches(r'^edelsten-\d{4}-\d\d-\d\d\.json$'));
    expect(find.textContaining('prêt : 1 note et 1 favori'), findsOneWidget);

    await newDevice(favorites: ['emerald']);
    await notes.save(text: 'Déjà ici.');
    await start(tester);
    await tap(tester, find.text('Ouvrir le grimoire'));
    await tap(tester, find.text('Notes'));
    await tap(tester, find.text('Les sauver ou les reprendre'));
    await tap(tester, restore);
    expect(
      find.text('Repris du fichier : 1 note et 1 favori.'),
      findsOneWidget,
    );
    await tap(tester, restore);
    expect(find.textContaining('Tout était déjà là'), findsOneWidget);

    // La note est là au retour, et les deux favoris aussi.
    await tap(tester, find.byTooltip('Retour'));
    expect(find.byType(NoteCard), findsNWidgets(2));
    expect(find.text('Portée au réveil.'), findsOneWidget);
    expect(await locator<UserRepository>().getFavorites(), {'emerald', 'ruby'});
    await tap(tester, find.text('Favoris'));
    expect(find.text('Rubis'), findsOneWidget);
    expect(find.text('Émeraude'), findsOneWidget);
  });

  testWidgets('dit quand une note est gardée en deux versions', (tester) async {
    await newDevice();
    await notes.save(text: 'ici');
    final mine = (await notes.getNotes()).single;
    files.content = Backup(
      notes: [Note(id: mine.id, text: 'là-bas', updated: mine.updated)],
      favorites: const {},
    ).encode();
    await start(tester, route: RoutesNames.backup);
    await tap(tester, restore);
    expect(find.textContaining('les deux versions'), findsOneWidget);
    expect(await notes.getNotes(), hasLength(2));
  });

  testWidgets('mauvais fichier, renoncement, panne : rien ne change', (
    tester,
  ) async {
    await newDevice(favorites: ['ruby']);
    await start(tester, route: RoutesNames.backup);
    await tap(tester, restore);
    expect(find.textContaining('Rien n’a changé'), findsNothing);

    files.content = 'autre chose';
    await tap(tester, restore);
    expect(find.textContaining('n’est pas une sauvegarde'), findsOneWidget);
    files.content = jsonEncode({'app': 'edelsten', 'version': 99});
    await tap(tester, restore);
    expect(find.textContaining('version plus récente'), findsOneWidget);
    files.working = false;
    await tap(tester, restore);
    expect(find.textContaining('impossible à lire'), findsOneWidget);
    await tap(tester, save);
    expect(find.textContaining('Fichier non créé'), findsOneWidget);
    expect(await locator<UserRepository>().getFavorites(), {'ruby'});

    // Menu refermé : on ne dit pas que c'est sauvé.
    files
      ..working = true
      ..accepted = false;
    await tap(tester, save);
    expect(find.textContaining('prêt'), findsNothing);
  });

  testWidgets('rien à sauver, ou notes illisibles : pas de fichier', (
    tester,
  ) async {
    await newDevice();
    await start(tester, route: RoutesNames.backup);
    expect(find.textContaining('Rien à sauver'), findsOneWidget);
    await tap(tester, save);
    expect(files.name, isNull);

    await notes.save(text: 'a');
    notes.working = false;
    await start(tester, route: RoutesNames.backup);
    expect(find.text('Notes ou favoris illisibles.'), findsOneWidget);
    expect(save, findsNothing);
    expect(restore, findsNothing);
    notes.working = true;
    await tap(tester, find.text('Réessayer'));
    expect(save, findsOneWidget);
  });

  testWidgets('s\'ouvre depuis « À propos »', (tester) async {
    await newDevice();
    await start(tester, route: RoutesNames.about);
    expect(find.byType(AboutView), findsOneWidget);
    await tap(
      tester,
      find.text('Sauver ou reprendre mes notes et mes favoris'),
    );
    expect(find.byType(BackupView), findsOneWidget);
  });

  testWidgets('tient sur un petit téléphone, en gros texte', (tester) async {
    await newDevice(favorites: ['ruby']);
    await start(
      tester,
      route: RoutesNames.backup,
      size: const Size(320, 480),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.textContaining('pas protégé'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
