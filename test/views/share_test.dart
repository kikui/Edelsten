import 'package:edelsten/core/repositories/note_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/services/stone_sharing.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/note/note.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

/// Le menu de partage du téléphone.
class FakeSheet extends SharePlatform {
  final List<ShareParams> shared = [];
  bool works = true;
  ShareResult result = const ShareResult('ok', ShareResultStatus.success);

  @override
  Future<ShareResult> share(ShareParams params) async {
    if (!works) throw Exception('pas de partage ici');
    shared.add(params);
    return result;
  }
}

void main() {
  const address = 'https://example.org/edelsten/#/stones/ruby';
  final onPhone = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });
  final onComputer = TargetPlatformVariant({
    TargetPlatform.linux,
    TargetPlatform.macOS,
    TargetPlatform.windows,
  });

  // Un seul pour tous : `SharePlus.instance` garde le premier rencontré.
  final sheet = FakeSheet();
  late List<String> copied;
  late bool canCopy;

  setUp(() {
    SharePlatform.instance = sheet
      ..shared.clear()
      ..works = true
      ..result = const ShareResult('ok', ShareResultStatus.success);
    copied = [];
    canCopy = true;
  });
  tearDown(() => locator.reset());

  Future<void> open(
    WidgetTester tester,
    Widget view, {
    Uri? site,
    String? catalog,
    List<(String, String?)> notes = const [],
  }) async {
    useMemoryStore();
    setupLocator(
      stoneRepository: StoneRepository(
        bundle: FakeBundle(catalog ?? sampleCatalog),
      ),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(sampleFeelings),
      ),
      stoneSharing: StoneSharing(site: site),
    );
    for (final (text, stoneId) in notes) {
      await locator<NoteRepository>().save(text: text, stoneId: stoneId);
    }
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          if (!canCopy) throw PlatformException(code: 'refusé');
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    // Un petit téléphone : les trois boutons doivent tenir.
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: view));
    await tester.pumpAndSettle();
  }

  Future<void> openRuby(WidgetTester tester, {Uri? site}) =>
      open(tester, const StoneView(uuidStone: 'ruby'), site: site);

  Future<void> share(WidgetTester tester) async {
    await openRuby(
      tester,
      site: Uri.parse('https://example.org/edelsten/?de=message#/stones/opal'),
    );
    await tester.tap(find.byTooltip('Partager'));
    await tester.pumpAndSettle();
  }

  test('l\'adresse d\'une fiche part de celle de l\'appli', () {
    for (final (site, expected) in [
      ('https://example.org', 'https://example.org#/stones/ruby'),
      ('https://example.org/', 'https://example.org/#/stones/ruby'),
      ('https://example.org/edelsten/?a=b#/stones/opal', address),
      ('http://localhost:8080/#/', 'http://localhost:8080/#/stones/ruby'),
    ]) {
      final found = StoneSharing(site: Uri.parse(site)).addressOf('ruby');
      expect('$found', expected);
      expect(RoutesNames.stoneIdOf(found?.fragment), 'ruby');
    }
    for (final site in ['', 'file:///edelsten/', 'example.org']) {
      expect(StoneSharing(site: Uri.parse(site)).addressOf('ruby'), isNull);
    }
  });

  test('avec une page par pierre, le lien mène à la sienne', () {
    for (final (site, expected) in [
      ('https://example.org', 'https://example.org/pierre/ruby.html'),
      ('https://example.org/#/', 'https://example.org/pierre/ruby.html'),
      (
        'https://example.org/edelsten/?a=b#/stones/opal',
        'https://example.org/edelsten/pierre/ruby.html',
      ),
      (
        'https://example.org/index.html#/stones/opal',
        'https://example.org/pierre/ruby.html',
      ),
    ]) {
      final sharing = StoneSharing(site: Uri.parse(site), stonePages: true);
      expect('${sharing.addressOf('ruby')}', expected);
    }
    final none = StoneSharing(site: Uri.parse(''), stonePages: true);
    expect(none.addressOf('ruby'), isNull);
  });

  testWidgets('sur un téléphone, ouvre le partage sans rien copier', (
    tester,
  ) async {
    await share(tester);
    final params = sheet.shared.single;
    expect('${params.uri}', address);
    expect(params.mailToFallbackEnabled, isFalse);
    expect(
      params.sharePositionOrigin,
      tester.getRect(find.byType(ShareButton)),
    );
    expect(copied, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  }, variant: onPhone);

  testWidgets('partage refermé sans rien choisir : rien de plus', (
    tester,
  ) async {
    sheet.result = const ShareResult('', ShareResultStatus.dismissed);
    await share(tester);
    expect(sheet.shared, hasLength(1));
    expect(copied, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  }, variant: onPhone);

  testWidgets('partage impossible sur ce téléphone : copie l\'adresse', (
    tester,
  ) async {
    sheet.works = false;
    await share(tester);
    expect(copied, [address]);
    expect(find.text('Adresse de la fiche copiée.'), findsOneWidget);
  }, variant: onPhone);

  testWidgets('sur un ordinateur, copie l\'adresse et le dit', (tester) async {
    await share(tester);
    expect(sheet.shared, isEmpty);
    expect(copied, [address]);
    expect(find.text('Adresse de la fiche copiée.'), findsOneWidget);
  }, variant: onComputer);

  testWidgets('copie refusée : montre l\'adresse à copier soi-même', (
    tester,
  ) async {
    canCopy = false;
    await share(tester);
    expect(find.text('Copie impossible. Adresse : $address'), findsOneWidget);
  }, variant: onComputer);

  testWidgets('sans adresse web connue, pas de bouton', (tester) async {
    await openRuby(tester);
    expect(find.byTooltip('Ajouter aux favoris'), findsOneWidget);
    expect(find.byTooltip('Partager'), findsNothing);
  });

  group('une note', () {
    // Plus longue que sa carte : elle part en entier.
    final long = List.generate(20, (line) => 'Ligne $line').join('\n');

    Future<void> shareNote(
      WidgetTester tester, {
      String text = 'Portée au réveil.',
      String? stoneId = 'ruby',
      NotesView view = const NotesView(),
      String? catalog,
    }) async {
      await open(tester, view, catalog: catalog, notes: [(text, stoneId)]);
      // Rien ne part tant qu'on ne le demande pas.
      expect(sheet.shared, isEmpty);
      expect(copied, isEmpty);
      await tester.tap(find.byTooltip('Partager la note'));
      await tester.pumpAndSettle();
    }

    testWidgets('sur un téléphone, part par le menu, avec sa pierre', (
      tester,
    ) async {
      await shareNote(tester, text: long);
      final params = sheet.shared.single;
      expect(params.text, '$long\n\nPierre : Rubis');
      expect(params.uri, isNull);
      expect(params.mailToFallbackEnabled, isFalse);
      expect(
        params.sharePositionOrigin,
        tester.getRect(find.byType(ShareNoteButton)),
      );
      expect(copied, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byType(NoteFormView), findsNothing);
    }, variant: onPhone);

    testWidgets('partage impossible sur ce téléphone : copiée', (tester) async {
      sheet.works = false;
      await shareNote(tester);
      expect(copied, ['Portée au réveil.\n\nPierre : Rubis']);
      expect(find.text('Note copiée.'), findsOneWidget);
    }, variant: onPhone);

    testWidgets('sur un ordinateur, copiée, avec sa pierre', (tester) async {
      await shareNote(tester, text: long);
      expect(sheet.shared, isEmpty);
      expect(copied, ['$long\n\nPierre : Rubis']);
      expect(find.text('Note copiée.'), findsOneWidget);
    }, variant: onComputer);

    testWidgets('sans pierre, le texte seul', (tester) async {
      await shareNote(tester, stoneId: null);
      expect(copied, ['Portée au réveil.']);
    }, variant: onComputer);

    testWidgets('sur les notes d\'une pierre, son nom part aussi', (
      tester,
    ) async {
      final ruby = (await StoneRepository(
        bundle: FakeBundle(sampleCatalog),
      ).getAllStones()).firstWhere((stone) => stone.id == 'ruby');
      await shareNote(tester, view: NotesView(stone: ruby));
      expect(copied, ['Portée au réveil.\n\nPierre : Rubis']);
    }, variant: onComputer);

    testWidgets('catalogue illisible : le texte part quand même', (
      tester,
    ) async {
      await shareNote(tester, catalog: 'illisible');
      expect(copied, ['Portée au réveil.']);
    }, variant: onComputer);

    testWidgets('trouvée par une recherche, elle part en entier, et seule', (
      tester,
    ) async {
      final text = '${'Loin. ' * 60}Un rêve bleu';
      await open(
        tester,
        const NotesView(),
        notes: [(text, 'ruby'), ('Une autre', null)],
      );
      await tester.enterText(find.byType(TextField), 'reve bleu');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Partager la note'));
      await tester.pumpAndSettle();
      expect(copied, ['$text\n\nPierre : Rubis']);
    }, variant: onComputer);

    testWidgets('copie refusée : le dit', (tester) async {
      canCopy = false;
      await shareNote(tester);
      expect(find.textContaining('Copie impossible.'), findsOneWidget);
    }, variant: onComputer);
  });
}
