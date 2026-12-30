import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/services/stone_sharing.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/routes/routes_names.dart';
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

  Future<void> openRuby(WidgetTester tester, {Uri? site}) async {
    useMemoryStore();
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(sampleFeelings),
      ),
      stoneSharing: StoneSharing(site: site),
    );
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
    await tester.pumpWidget(
      const MaterialApp(home: StoneView(uuidStone: 'ruby')),
    );
    await tester.pumpAndSettle();
  }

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
}
