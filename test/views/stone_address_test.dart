import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/home/home.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';

void main() {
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

  /// L'appli ouverte (ou rechargée) à cette adresse.
  Future<void> openAt(WidgetTester tester, String address) async {
    tester.view.physicalSize = const Size(400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.defaultRouteNameTestValue = address;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
  }

  /// L'adresse changée dans la barre du navigateur, appli déjà ouverte.
  Future<void> typeAddress(WidgetTester tester, String address) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        MethodCall('pushRouteInformation', {'location': address}),
      ),
      (_) {},
    );
    await tester.pumpAndSettle();
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
  }

  test('une adresse de fiche, et rien d\'autre, désigne une pierre', () {
    expect(RoutesNames.stone('rose-quartz'), '/stones/rose-quartz');
    for (final address in [
      '/stones/rose-quartz',
      '/stones/rose-quartz/',
      '/stones/Rose-Quartz',
      '/stones/rose-quartz?source=message',
    ]) {
      expect(RoutesNames.stoneIdOf(address), 'rose-quartz', reason: address);
    }
    for (final address in [
      null,
      '/',
      '/stones',
      '/stones/',
      '/stones?a=b',
      '/stones/ruby/notes',
      '/feelings',
    ]) {
      expect(RoutesNames.stoneIdOf(address), isNull, reason: address);
    }
  });

  testWidgets('la fiche s\'ouvre par son adresse, retour à la liste', (
    tester,
  ) async {
    await openAt(tester, '/stones/ruby');
    expect(find.byType(StoneView), findsOneWidget);
    expect(find.text('Rubis'), findsOneWidget);
    expect(find.text('Les plus partagés'), findsOneWidget);

    await tester.tap(find.byTooltip('Ajouter aux favoris'));
    await tester.pumpAndSettle();
    await goBack(tester);
    expect(find.byType(StoneListItem), findsWidgets);
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);
  });

  testWidgets('voter sur une fiche ouverte par son adresse change l\'accueil', (
    tester,
  ) async {
    await openAt(tester, '/stones/ruby');
    await tester.ensureVisible(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pareil pour moi (7)'));
    await tester.pumpAndSettle();
    await goBack(tester);
    Navigator.of(tester.element(find.byType(StonesView))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(HomeView), findsOneWidget);
    expect(find.text('9 personnes sur 11'), findsOneWidget);
  });

  testWidgets('ouvrir une fiche dans l\'appli donne son adresse', (
    tester,
  ) async {
    await openAt(tester, '/');
    // Selon la longueur de la phrase du jour, d'autres cartes plus bas la nomment.
    await tester.tap(find.text('Rubis').first);
    await tester.pumpAndSettle();
    final route = ModalRoute.of(tester.element(find.byType(StoneView)));
    expect(route?.settings.name, '/stones/ruby');
  });

  testWidgets('l\'adresse changée appli ouverte mène à l\'autre fiche', (
    tester,
  ) async {
    await openAt(tester, '/stones/ruby');
    await typeAddress(tester, '/stones/amethyst');
    expect(find.text('Améthyste'), findsOneWidget);
    await goBack(tester);
    expect(find.text('Rubis'), findsOneWidget);
  });

  testWidgets('une pierre inconnue le dit et laisse revenir à la liste', (
    tester,
  ) async {
    await openAt(tester, '/stones/kryptonite');
    expect(find.text('Cette pierre est introuvable.'), findsOneWidget);
    await goBack(tester);
    expect(find.byType(StoneListItem), findsWidgets);
  });
}
