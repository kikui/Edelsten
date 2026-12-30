import 'dart:async';
import 'dart:io';

import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/app_install.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/backup/backup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

const _iphone =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko)';

void main() {
  const button = 'Installer l’appli';
  const byHand = 'Mettre sur l’écran d’accueil';
  const close = 'Ne plus proposer d’installer';

  void setUpWith(AppInstall install, {UserRepository? user}) => setupLocator(
    stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
    feelingRepository: SampleFeelingRepository(
      bundle: FakeBundle(sampleFeelings),
    ),
    userRepository: user,
    appInstall: install,
  );

  setUp(useMemoryStore);
  tearDown(() => locator.reset());

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(480, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MyApp(key: UniqueKey()));
    await tester.pumpAndSettle();
  }

  Future<void> openAbout(WidgetTester tester) async {
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushNamed(RoutesNames.about);
    await tester.pumpAndSettle();
  }

  testWidgets('déjà installée, ou impossible ici : rien', (tester) async {
    setUpWith(AppInstall());
    await start(tester);
    expect(find.byIcon(Icons.add_to_home_screen), findsNothing);
    expect(find.byTooltip(close), findsNothing);
    await openAbout(tester);
    expect(find.byIcon(Icons.add_to_home_screen), findsNothing);
  });

  testWidgets('le navigateur est prêt : un appui pose sa question, une fois', (
    tester,
  ) async {
    var asked = 0;
    final answer = Completer<void>();
    final install = AppInstall(InstallWay.none, () {
      asked++;
      return answer.future;
    });
    setUpWith(install);
    await start(tester);
    expect(find.text(button), findsNothing);

    // Il ne l'est souvent qu'après l'ouverture.
    install.value = InstallWay.button;
    await tester.pumpAndSettle();
    await tester.tap(find.text(button));
    // Dans l'appui même, sinon le navigateur refuse.
    expect(asked, 1);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(button), findsNothing);

    answer.completeError(StateError('refusée'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('sur iPhone, la marche à suivre, et sauver ses notes avant', (
    tester,
  ) async {
    setUpWith(AppInstall(InstallWay.shareMenu));
    await start(tester);
    await tester.tap(find.text(byHand));
    await tester.pumpAndSettle();
    expect(find.textContaining('Touche Partager'), findsOneWidget);
    expect(find.textContaining('« Sur l’écran d’accueil »'), findsOneWidget);
    expect(find.textContaining('démarre vide'), findsOneWidget);

    await tester.tap(find.text('Compris'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(byHand), findsOneWidget);

    await tester.tap(find.text(byHand));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sauver mes notes'));
    await tester.pumpAndSettle();
    expect(find.byType(BackupView), findsOneWidget);
  });

  testWidgets('masquée, elle ne revient que dans « À propos »', (tester) async {
    setUpWith(AppInstall(InstallWay.shareMenu));
    await start(tester);
    await tester.tap(find.byTooltip(close));
    await tester.pumpAndSettle();
    expect(find.text(byHand), findsNothing);

    await start(tester);
    expect(find.text(byHand), findsNothing);
    await openAbout(tester);
    await tester.tap(find.text(byHand));
    await tester.pumpAndSettle();
    expect(find.textContaining('Touche Partager'), findsOneWidget);
  });

  testWidgets('sans stockage, elle se propose et se masque quand même', (
    tester,
  ) async {
    setUpWith(AppInstall(InstallWay.button), user: _NoStore());
    await start(tester);
    await tester.tap(find.byTooltip(close));
    await tester.pumpAndSettle();
    expect(find.text(button), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('les navigateurs d\'iPhone et d\'iPad qui savent le faire', () {
    const mac =
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) '
        'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15';
    expect(
      addsFromShareMenu('$_iphone Version/26.0 Mobile Safari/604.1', 5),
      isTrue,
    );
    expect(
      addsFromShareMenu('$_iphone CriOS/140.0 Mobile Safari/604.1', 5),
      isTrue,
    );
    expect(addsFromShareMenu(mac, 5), isTrue, reason: 'un iPad');
    expect(addsFromShareMenu(mac, 0), isFalse, reason: 'un Mac');
    expect(
      addsFromShareMenu('$_iphone Mobile/15E148 Instagram 400.0', 5),
      isFalse,
    );
    expect(
      addsFromShareMenu('$_iphone GSA/400.0 Mobile Safari/604.1', 5),
      isFalse,
    );
    expect(
      addsFromShareMenu(
        'Mozilla/5.0 (Linux; Android 16) AppleWebKit/537.36 (KHTML, like '
        'Gecko) Chrome/140.0 Mobile Safari/537.36',
        5,
      ),
      isFalse,
    );
  });

  test('la page garde la proposition du navigateur avant l\'appli', () {
    final page = File('web/index.html').readAsStringSync();
    final listens = page.indexOf("addEventListener('beforeinstallprompt'");
    expect(listens, isNonNegative);
    expect(page.indexOf('flutter_bootstrap.js" async'), greaterThan(listens));
    expect(page, contains("addEventListener('appinstalled'"));
  });
}

class _NoStore extends UserRepository {
  @override
  Future<bool> isInstallHidden() => throw StateError('stockage en panne');

  @override
  Future<void> hideInstall() => throw StateError('stockage en panne');
}
