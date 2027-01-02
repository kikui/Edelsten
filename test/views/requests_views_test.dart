import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/sample_request_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';
import '../support/sample_catalog.dart';
import '../support/sample_feelings.dart';
import '../support/sample_requests.dart';

void main() {
  late FlakyRequests requests;

  setUp(() {
    useMemoryStore();
    requests = FlakyRequests(
      SampleRequestRepository(bundle: FakeBundle(sampleRequests)),
    );
    setupLocator(
      stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
      feelingRepository: SampleFeelingRepository(
        bundle: FakeBundle(sampleFeelings),
      ),
      correctionRepository: SampleCorrectionRepository(
        bundle: FakeBundle('[]'),
      ),
      requestRepository: requests,
    );
  });
  tearDown(() => locator.reset());

  Future<void> start(WidgetTester tester, [String? route]) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
    if (route != null) {
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushNamed(route);
    }
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
  }

  final ask = find.widgetWithText(FilledButton, 'Demander cette pierre');
  Finder panel(String name) => find.widgetWithText(RequestPanel, name);
  bool enabled(WidgetTester tester, Finder button) =>
      tester.widget<ButtonStyleButton>(button).enabled;

  testWidgets('de l\'accueil à une demande', (tester) async {
    await start(tester);
    await tap(tester, find.text('Demander une pierre absente'));
    expect(find.text('Pierres demandées'), findsOneWidget);
    expect(find.textContaining('soutiens inventés'), findsOneWidget);
    expect(enabled(tester, ask), isFalse);

    await type(tester, 'séraphinite');
    await tap(tester, ask);
    expect(find.text('« Séraphinite » est demandée, merci.'), findsOneWidget);
    expect(
      find.descendant(
        of: panel('Séraphinite'),
        matching: find.text('Demandée par toi seulement'),
      ),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextField, 'séraphinite'), findsNothing);
  });

  testWidgets('une recherche sans résultat mène à la demande, déjà écrite', (
    tester,
  ) async {
    await start(tester, RoutesNames.stones);
    await tap(tester, find.text('Chercher une pierre'));
    await type(tester, 'rubi');
    expect(find.text('Demander cette pierre'), findsNothing);
    await type(tester, 'sugilite');
    await tap(tester, find.text('Demander cette pierre'));
    expect(find.byType(StoneRequestsView), findsOneWidget);
    await tap(tester, ask);
    expect(panel('Sugilite'), findsOneWidget);
  });

  testWidgets('la réponse s\'annonce à part du nom du champ', (tester) async {
    await start(tester, RoutesNames.requests);
    await type(tester, 'Pierre inventée');
    await tap(tester, ask);
    final answer = find.text('« Pierre inventée » est demandée, merci.');
    expect(
      tester.getSemantics(answer),
      isSemantics(
        label: '« Pierre inventée » est demandée, merci.',
        isLiveRegion: true,
      ),
    );
    expect(
      tester.getSemantics(find.byType(EditableText)),
      isSemantics(label: 'Nom de la pierre', isTextField: true),
    );
  });

  testWidgets('taper ferme l\'infobulle du bouton resté sous la souris', (
    tester,
  ) async {
    await start(tester, RoutesNames.stones);
    final button = find.byTooltip('Rechercher');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await tap(tester, button);
    await mouse.moveTo(tester.getCenter(find.byTooltip('Fermer la recherche')));
    await tester.pumpAndSettle();
    expect(find.text('Fermer la recherche'), findsOneWidget);

    // Dans un navigateur, elle ferait perdre le champ quand les propositions
    // se ferment (firebase/essai.parcours.js l'essaie).
    await type(tester, 'rub');
    expect(find.text('Fermer la recherche'), findsNothing);
  });

  testWidgets('ce qu\'on tape est d\'abord comparé à ce qui existe', (
    tester,
  ) async {
    await start(tester, RoutesNames.requests);
    await type(tester, 'RUBIS');
    expect(find.text('« Rubis » est déjà dans le grimoire.'), findsOneWidget);
    expect(enabled(tester, ask), isFalse);
    await type(tester, 'corindon rouge');
    expect(
      find.text(
        '« Corindon rouge » est un autre nom de « Rubis », déjà dans le '
        'grimoire.',
      ),
      findsOneWidget,
    );
    expect(enabled(tester, ask), isFalse);
    await type(tester, 'www.exemple.test');
    expect(find.text('Pas de lien.'), findsOneWidget);
    await type(tester, 'lazulite');
    expect(find.textContaining('Déjà demandée par 9'), findsOneWidget);
    await tap(tester, find.text('Soutenir cette demande'));
    expect(find.text('Je la veux aussi (10)'), findsOneWidget);
    await type(tester, 'lazulite');
    expect(find.text('Tu la demandes déjà.'), findsOneWidget);
    await type(tester, 'rubis');
    await tap(tester, find.text('Lire la fiche Rubis'));
    expect(find.byType(StoneView), findsOneWidget);
  });

  testWidgets('soutenir puis retirer, sans changer l\'ordre', (tester) async {
    await start(tester, RoutesNames.requests);
    await tap(tester, find.text('Je la veux aussi (1)'));
    expect(find.text('Je la veux aussi (2)'), findsOneWidget);
    expect(
      tester.getTopLeft(panel('Scapolite')).dy,
      greaterThan(tester.getTopLeft(panel('Œil-de-faucon')).dy),
    );
    await tap(tester, find.text('Je la veux aussi (2)'));
    expect(find.text('Je la veux aussi (1)'), findsOneWidget);
  });

  testWidgets('signaler une demande', (tester) async {
    await start(tester, RoutesNames.requests);
    final flag = find.byTooltip('Signaler cette demande : Lazulite');
    await tap(tester, flag);
    await tap(tester, find.text('Annuler'));
    expect(panel('Lazulite'), findsOneWidget);
    await tap(tester, flag);
    await tap(tester, find.text('Signaler'));
    expect(panel('Lazulite'), findsNothing);
    expect(find.text('Demande signalée, merci.'), findsOneWidget);
    await type(tester, 'Lazulite');
    await tap(tester, ask);
    expect(find.textContaining('est masquée'), findsOneWidget);
  });

  testWidgets('en panne, ce qui est tapé reste', (tester) async {
    await start(tester, RoutesNames.requests);
    await type(tester, 'Séraphinite');
    requests.working = false;
    await tap(tester, ask);
    expect(find.text('Demande impossible, réessaye.'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Séraphinite'), findsOneWidget);
    await tap(tester, find.text('Je la veux aussi (9)'));
    expect(find.text('Soutien non enregistré, réessaye.'), findsOneWidget);
    requests.working = true;
    await tap(tester, ask);
    expect(panel('Séraphinite'), findsOneWidget);
  });

  testWidgets('illisibles, on réessaie', (tester) async {
    requests.working = false;
    await start(tester, RoutesNames.requests);
    expect(find.text('Demandes indisponibles.'), findsOneWidget);
    requests.working = true;
    await tap(tester, find.text('Réessayer'));
    expect(panel('Lazulite'), findsOneWidget);
  });

  testWidgets('dix demandes : il faut en retirer une', (tester) async {
    for (var i = 0; i < StoneRequest.maxSupported; i++) {
      await requests.support('Pierre $i');
    }
    await start(tester, RoutesNames.requests);
    await type(tester, 'Séraphinite');
    expect(find.textContaining('10 pierres au plus'), findsOneWidget);
    expect(enabled(tester, ask), isFalse);
  });

  testWidgets('dans « Mes ressentis », à retirer une par une ou d\'un coup', (
    tester,
  ) async {
    for (final name in ['Lazulite', 'Séraphinite', 'Rubis']) {
      await requests.support(name);
    }
    await start(tester, RoutesNames.myFeelings);
    expect(find.text('Demandée par 10 personnes'), findsOneWidget);
    // Entrée au catalogue depuis.
    expect(
      find.descendant(
        of: panel('Rubis'),
        matching: find.text('Lire la fiche Rubis'),
      ),
      findsOneWidget,
    );
    await tap(
      tester,
      find.descendant(
        of: panel('Séraphinite'),
        matching: find.text('Ne plus la demander'),
      ),
    );
    expect(panel('Séraphinite'), findsNothing);

    requests.working = false;
    await tap(tester, find.text('Ne plus la demander').first);
    expect(find.textContaining('Soutien non retiré'), findsOneWidget);
    requests.working = true;

    await tap(tester, find.text('Tout effacer'));
    expect(find.textContaining('à retirer : 2.'), findsOneWidget);
    await tap(tester, find.text('Tout effacer').last);
    expect(find.byType(RequestPanel), findsNothing);
    expect(await requests.getMine(), isEmpty);
  });
}
