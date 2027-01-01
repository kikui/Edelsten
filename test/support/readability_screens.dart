import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/draft_repository.dart';
import 'package:edelsten/core/repositories/note_repository.dart';
import 'package:edelsten/core/repositories/quote_repository.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/sample_request_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/app_install.dart';
import 'package:edelsten/core/services/daily_quota.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/core/services/stone_sharing.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_data.dart';
import 'keyboard.dart';
import 'readability.dart';
import 'sample_catalog.dart';
import 'sample_corrections.dart';
import 'sample_feelings.dart';
import 'sample_requests.dart';

/// Quatre nouvelles pierres, dont le rubis, demandé par `fill`.
final _withNew = datedCatalog({
  'amethyst': 90,
  'emerald': 3,
  'obsidian': 2,
  'quartz': 1,
  'ruby': 1,
});

/// Chaque écran se lit-il par tous ? Contraste, textes agrandis deux fois, taille
/// et nom des boutons, titres, parcours au clavier. Un écran nouveau s'ajoute à [_screens].
///
/// Un fichier de test par partie de l'appli (test/views/readability_…_test.dart) : changer les notes ne relance que les leurs.
void checkReadability(Part part) {
  final screens = {
    for (final MapEntry(key: name, value: open) in _screens.entries)
      if (_partOf(name) == part) name: open,
  };
  final wideScreens = _wideScreens.where(screens.containsKey);

  late FlakyFeelings feelings;
  late FlakyCorrections corrections;
  late FlakyRequests requests;
  late FlakyNotes notes;

  late FakeBundle catalog;
  late FakeBundle community;
  late NetworkStatus network;
  late AppInstall install;

  setUpAll(loadRoboto);

  setUp(() {
    useMemoryStore(favorites: ['ruby']);
    community = FakeBundle(sampleChakras);
    feelings = FlakyFeelings(SampleFeelingRepository(bundle: community));
    corrections = FlakyCorrections(
      SampleCorrectionRepository(bundle: FakeBundle(sampleCorrections)),
    );
    requests = FlakyRequests(
      SampleRequestRepository(bundle: FakeBundle(sampleRequests)),
    );
    notes = FlakyNotes();
    catalog = FakeBundle(sampleCatalog);
    network = NetworkStatus();
    install = AppInstall();
    setupLocator(
      stoneRepository: StoneRepository(bundle: catalog),
      feelingRepository: feelings,
      correctionRepository: corrections,
      requestRepository: requests,
      noteRepository: notes,
      networkStatus: network,
      appInstall: install,
      quoteRepository: QuoteRepository(
        bundle: FakeBundle(sampleQuotes(['Une phrase'])),
      ),
      stoneSharing: StoneSharing(site: Uri.parse('https://exemple.test/')),
    );
  });
  tearDown(() => locator.reset());

  /// À appeler dans le test : ce que `setUp` attend y bloquerait.
  Future<void> fill() async {
    // De quoi montrer aussi ce que j'ai écrit, voté et approuvé.
    await notes.save(text: 'Ma note sur le rubis', stoneId: 'ruby');
    await feelings.publish(
      stoneId: 'ruby',
      author: 'Essai',
      words: {FeelingWord.energie},
      chakras: Chakra.values.toSet(),
      text: 'Mon texte',
    );
    final others = (await feelings.getFeelings('ruby')).where((f) => !f.mine);
    await feelings.setVote(others.first, voted: true);
    await corrections.propose(
      stoneId: 'ruby',
      field: StoneField.group,
      value: 'Autre famille',
      source: 'https://fr.wikipedia.org/wiki/Exemple',
      author: 'Essai',
    );
    await corrections.setApproval(
      (await corrections.getCorrections('ruby')).firstWhere((c) => c.adopted),
      approved: true,
    );
    await requests.support('Lazulite');
    await requests.support('Rubis');
  }

  /// D'autres favoris, pour que des ressentis reviennent de l'un à l'autre.
  Future<void> recur() async {
    community.json = sampleRecurring;
    await locator<UserRepository>().saveFavorites({
      'amethyst',
      'emerald',
      'ruby',
    });
  }

  void breakAll() {
    feelings.working = false;
    corrections.working = false;
    requests.working = false;
    notes.working = false;
  }

  /// La communauté est alors celle en ligne : l'exemple n'a pas besoin du réseau.
  void goOffline() {
    breakAll();
    feelings.isSample = false;
    corrections.isSample = false;
    requests.isSample = false;
    network.value = true;
  }

  /// En ligne aussi, un jour où l'offre gratuite est épuisée.
  void exhaust() {
    breakAll();
    feelings.isSample = false;
    corrections.isSample = false;
    requests.isSample = false;
    locator<DailyQuota>().exhaust();
  }

  for (final (label, size, scale) in const [
    ('téléphone', Size(390, 844), 1.0),
    ('petit téléphone, texte doublé', Size(320, 568), 2.0),
    ('téléphone couché', Size(700, 360), 1.0),
    ('petit téléphone couché, texte doublé', Size(568, 320), 2.0),
    ('ordinateur', Size(1366, 768), 1.0),
    ('petite fenêtre, texte doublé', Size(900, 500), 2.0),
  ]) {
    for (final MapEntry(key: name, value: open) in screens.entries) {
      // Les autres ne sont que des variantes de ceux-là.
      if (size.width >= 900 && !wideScreens.contains(name)) continue;
      final lying = size.width < 900 && size.width > size.height;
      // Couchée, la fiche n'a rien à agrandir.
      if (lying && name == 'fiche agrandie') continue;
      if (lying && scale > 1 && !_isLow(name)) continue;
      testWidgets('$name ($label)', (tester) async {
        final semantics = tester.ensureSemantics();
        if (name.contains('qui reviennent')) await recur();
        if (name.contains('la suite')) community.json = sampleMany;
        await fill();
        if (name.contains('en panne')) breakAll();
        if (name.contains('hors connexion')) goOffline();
        if (name.contains('nouvelles')) catalog.json = _withNew;
        if (name.contains('installer')) install.value = InstallWay.shareMenu;
        if (name.contains('offre épuisée')) exhaust();
        await _start(tester, size, scale);
        await open(tester);
        await _settle(tester);
        await _check(
          tester,
          cropping: scale > 1,
          // Mêmes couleurs couché que debout : seule la place change.
          // Sauf la fiche, où la photo est à côté du texte.
          colors:
              size.height > size.width || (lying && name == 'fiche, Résumé'),
        );
        semantics.dispose();
      });
    }
  }

  for (final (name, size) in [
    for (final name in screens.keys) (name, const Size(390, 844)),
    for (final name in wideScreens) (name, const Size(1366, 768)),
    for (final name in wideScreens)
      if (_isLow(name)) (name, const Size(740, 360)),
  ]) {
    testWidgets('$name (au clavier, ${size.width.round()})', (tester) async {
      if (name.contains('qui reviennent')) await recur();
      if (name.contains('la suite')) community.json = sampleMany;
      await fill();
      if (name.contains('en panne')) breakAll();
      if (name.contains('nouvelles')) catalog.json = _withNew;
      if (name.contains('installer')) install.value = InstallWay.shareMenu;
      await _start(tester, size, 1);
      await _screens[name]!(tester);
      await _settle(tester);
      final finder = _mainScrollable(tester);
      final list = finder == null
          ? null
          : tester.state<ScrollableState>(finder).position;
      expect(await tabProblems(tester, list: list), isEmpty);
    });
  }

  if (part == Part.stones) {
    testWidgets('une pierre de la liste se dit d\'un bloc, son favori à part', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _start(tester, const Size(390, 844), 1);
      await _go(tester, RoutesNames.stones);
      expect(
        find.bySemanticsLabel('Améthyste, Une pierre d’exemple'),
        findsOneWidget,
      );
      final favorite = tester.getSemantics(find.byType(FavoryButton).first);
      expect(favorite.getSemanticsData().label, 'Améthyste');
      expect(favorite.getSemanticsData().tooltip, 'Ajouter aux favoris');
      semantics.dispose();
    });
  }

  if (part == Part.stone) {
    testWidgets('les données de la fiche se disent avec leur nom', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _start(tester, const Size(390, 2400), 1);
      await _openTab(tester, 'Résumé');
      expect(find.bySemanticsLabel(RegExp('Provenance')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp(r'^Dureté.*\n9$')), findsOneWidget);
      await _openTab(tester, 'Photos');
      expect(find.bySemanticsLabel(RegExp('Photo : Rubis')), findsWidgets);
      semantics.dispose();
    });

    testWidgets('titre, correction et source se disent chacun à part', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await fill();
      await _start(tester, const Size(390, 2400), 1);
      await _openTab(tester, 'Résumé');
      expect(find.bySemanticsLabel('Corrections proposées'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Communauté[^\n]*\nAvec 3 approbations[^\n]*$'),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Source : fr.wikipedia.org'), findsWidgets);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel(RegExp('^Essai .toi.')))
            .flagsCollection
            .isLink,
        isFalse,
      );
      semantics.dispose();
    });

    testWidgets('en grand texte, le résumé rétrécit plutôt que d\'être coupé', (
      tester,
    ) async {
      await _start(tester, const Size(360, 640), 2);
      await _go(tester, RoutesNames.stone('ruby'));
      expect(find.text('Une pierre d’exemple'), findsOneWidget);
      expect(croppedTexts(), isNot(contains('Une pierre d’exemple')));
    });
  }

  if (part == Part.home) {
    testWidgets('ce que Flutter dit lui-même est en français', (tester) async {
      await _start(tester, const Size(390, 844), 1);
      final context = tester.element(find.byType(LogoWidget));
      expect(MaterialLocalizations.of(context).closeButtonTooltip, 'Fermer');
      expect(Localizations.localeOf(context).languageCode, 'fr');
    });
  }
}

/// Les parties de l'appli, chacune avec son fichier de test.
enum Part { home, stones, favorites, notes, stone, compare, forms, community }

/// Un écran qui n'entre dans aucune partie arrête les tests : il ne serait contrôlé nulle part.
Part _partOf(String name) => switch (name.split(RegExp('[ ,]')).first) {
  'accueil' || 'installer' || 'à' => Part.home,
  'liste' || 'filtres' || 'recherche' => Part.stones,
  'favoris' => Part.favorites,
  'notes' || 'écrire' || 'choisir' || 'supprimer' || 'sauver' => Part.notes,
  'fiche' => Part.stone,
  'comparer' => Part.compare,
  'dire' || 'brouillon' || 'proposer' => Part.forms,
  'chercher' || 'mes' => Part.community,
  'pierres' =>
    name.startsWith('pierres demandées') ? Part.community : Part.stones,
  _ => throw StateError('À quelle partie appartient « $name » ?'),
};

typedef _Open = Future<void> Function(WidgetTester tester);

final Map<String, _Open> _screens = {
  'accueil': (_) async {},
  'accueil en panne': (_) async {},
  'accueil hors connexion': (_) async {},
  'accueil, installer': (_) async {},
  'accueil, nouvelles pierres': (_) async {},
  'installer sur iPhone': (tester) =>
      _tap(tester, find.text('Mettre sur l’écran d’accueil')),
  'à propos, installer': (tester) => _go(tester, RoutesNames.about),
  'accueil, offre épuisée': (_) async {},
  'liste des pierres': (tester) => _go(tester, RoutesNames.stones),
  'liste, recherche ouverte': (tester) async {
    await _go(tester, RoutesNames.stones);
    await _tap(tester, find.byTooltip('Rechercher'));
    await tester.enterText(find.byType(TextField), 'ru');
  },
  'filtres': (tester) async {
    await _go(tester, RoutesNames.stones);
    await _tap(tester, find.byTooltip('Trier et filtrer'));
    await _tap(tester, find.widgetWithText(FilterChip, 'Rouge'));
  },
  'filtres, tous les pays': (tester) async {
    await _go(tester, RoutesNames.stones);
    await _tap(tester, find.byTooltip('Trier et filtrer'));
    await _tap(tester, find.text('Voir les 15 pays'));
    await _tap(tester, find.widgetWithText(FilterChip, 'Royaume-Uni'));
  },
  'liste triée par ressentis': (tester) async {
    await _go(tester, RoutesNames.stones);
    await _tap(tester, find.byTooltip('Trier et filtrer'));
    await _tap(tester, find.text('Les plus ressenties'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Voir 5 pierres'));
  },
  'filtres, tri choisi': (tester) async {
    await _go(tester, RoutesNames.stones);
    await _tap(tester, find.byTooltip('Trier et filtrer'));
    await _tap(tester, find.text('Les plus ressenties'));
  },
  'filtres, ressentis en panne': (tester) =>
      _screens['filtres, tri choisi']!(tester),
  'favoris triés par dureté': (tester) async {
    await _screens['favoris']!(tester);
    await _tap(tester, find.byTooltip('Trier et filtrer'));
    await _tap(tester, find.text('Les plus dures'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Voir 1 pierre'));
  },
  'liste filtrée': (tester) async {
    await _screens['filtres']!(tester);
    await _tap(tester, find.widgetWithText(FilledButton, 'Voir 1 pierre'));
  },
  'favoris': (tester) async {
    await _go(tester, RoutesNames.stones);
    await _tap(tester, find.text('Favoris'));
  },
  'favoris qui reviennent': (tester) => _screens['favoris']!(tester),
  'favoris qui reviennent, en panne': (tester) => _screens['favoris']!(tester),
  'notes': (tester) async {
    await _go(tester, RoutesNames.stones);
    await _tap(tester, find.text('Notes'));
  },
  'notes, recherche': (tester) => _searchNotes(tester, 'rubis'),
  'notes, rien trouvé': (tester) => _searchNotes(tester, 'introuvable'),
  'notes en panne': (tester) => _go(tester, RoutesNames.notes),
  'écrire une note': (tester) async {
    await _go(tester, RoutesNames.notes);
    await _tap(tester, find.text('Ma note sur le rubis'));
  },
  'choisir une pierre': (tester) async {
    await _screens['écrire une note']!(tester);
    await _tap(tester, find.widgetWithText(InputChip, 'Rubis'));
  },
  'supprimer une note': (tester) async {
    await _go(tester, RoutesNames.notes);
    await _tap(tester, find.byTooltip('Supprimer la note'));
  },
  for (final tab in ['Ressentis', 'Résumé', 'Histoires', 'Photos', 'Sources'])
    'fiche, $tab': (tester) => _openTab(tester, tab),
  'fiche, mot touché': (tester) async {
    await _openTab(tester, 'Ressentis');
    await _tap(tester, find.text('Énergie').first);
  },
  'fiche, chakra touché': (tester) async {
    await _openTab(tester, 'Ressentis');
    await _tap(tester, find.text('Cœur (9 personnes)'));
  },
  'fiche, la suite': (tester) async {
    await _openTab(tester, 'Ressentis');
    await _tap(tester, find.text('Sommeil').first);
  },
  'fiche, la suite lue': (tester) async {
    await _screens['fiche, la suite']!(tester);
    await _tap(tester, find.text('En voir d’autres'));
  },
  'fiche agrandie': (tester) async {
    await _openTab(tester, 'Ressentis');
    await _tap(tester, find.bySemanticsLabel('Agrandir ou réduire la fiche'));
  },
  'fiche, Résumé à plusieurs pays': (tester) async {
    await _go(tester, RoutesNames.stone('amethyst'));
    await _openTab(tester, 'Résumé');
  },
  'pierres de la même famille': (tester) async {
    await _screens['fiche, Résumé à plusieurs pays']!(tester);
    await _tap(tester, find.text('Silicates'));
  },
  'fiche en panne': (tester) => _openTab(tester, 'Résumé'),
  'fiche hors connexion': (tester) => _openTab(tester, 'Ressentis'),
  'fiche, offre épuisée': (tester) => _openTab(tester, 'Ressentis'),
  'fiche introuvable': (tester) => _go(tester, RoutesNames.stone('absente')),
  'comparer, choisir': (tester) async {
    await _go(tester, RoutesNames.stone('ruby'));
    await _tap(tester, find.byTooltip('Comparer avec une autre pierre'));
  },
  'comparer': (tester) async {
    await _screens['comparer, choisir']!(tester);
    await _tap(tester, find.widgetWithText(ListTile, 'Quartz'));
  },
  'comparer en panne': (tester) => _screens['comparer']!(tester),
  'comparer hors connexion': (tester) => _screens['comparer']!(tester),
  'dire son ressenti': (tester) async {
    await _go(tester, RoutesNames.stone('quartz'));
    await _tap(tester, find.text('Dire mon ressenti'));
    await _tap(tester, find.widgetWithText(FilterChip, 'Calme'));
    await _type(tester, 'Avec tes mots (facultatif)', 'www.exemple.test');
  },
  'brouillon gardé': (tester) async {
    await locator<DraftRepository>().save('feeling/quartz', {
      'words': ['calme'],
      'chakras': <String>[],
      'text': 'Mon texte',
      'author': 'Essai',
    });
    await _go(tester, RoutesNames.stone('quartz'));
    await _tap(tester, find.text('Dire mon ressenti'));
  },
  'proposer une correction': (tester) async {
    await _openTab(tester, 'Résumé');
    await _tap(tester, find.text('Proposer une correction'));
    await _type(tester, 'Source : l’adresse de la page', 'exemple');
  },
  'proposer une photo': (tester) async {
    await _openTab(tester, 'Photos');
    await _tap(tester, find.text('Proposer une photo'));
    await _type(tester, 'Le lien de la photo', 'exemple');
  },
  'chercher par ressenti': (tester) => _go(tester, RoutesNames.feelings),
  'chercher par ressenti, mot choisi': (tester) async {
    await _go(tester, RoutesNames.feelings);
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Énergie'));
  },
  'chercher par ressenti, chakra choisi': (tester) async {
    await _go(tester, RoutesNames.feelings);
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Cœur'));
  },
  'pierres demandées': (tester) => _go(tester, RoutesNames.requests),
  'pierres demandées, déjà au catalogue': (tester) async {
    await _go(tester, RoutesNames.requests);
    await _type(tester, 'Nom de la pierre', 'rubis');
  },
  'pierres demandées, nom refusé': (tester) async {
    await _go(tester, RoutesNames.requests);
    await _type(tester, 'Nom de la pierre', 'www.exemple.test');
  },
  'pierres demandées hors connexion': (tester) =>
      _go(tester, RoutesNames.requests),
  'pierres demandées, offre épuisée': (tester) =>
      _go(tester, RoutesNames.requests),
  'pierres demandées, brouillon gardé': (tester) async {
    await locator<DraftRepository>().save('request', {'name': 'Séraphinite'});
    await _go(tester, RoutesNames.requests);
  },
  'recherche sans résultat': (tester) async {
    await _go(tester, RoutesNames.stones);
    await _tap(tester, find.byTooltip('Rechercher'));
    await tester.enterText(find.byType(TextField), 'lazulite');
  },
  'mes ressentis': (tester) => _go(tester, RoutesNames.myFeelings),
  'sauver ses notes': (tester) => _go(tester, RoutesNames.backup),
  'sauver ses notes en panne': (tester) => _go(tester, RoutesNames.backup),
  'à propos': (tester) => _go(tester, RoutesNames.about),
};

/// La fiche, les listes de pierres, les favoris, les notes, les formulaires,
/// choisir une pierre : ils se rangent autrement sur un téléphone couché.
bool _isLow(String name) =>
    name.startsWith('fiche') ||
    name.startsWith('liste') ||
    name.startsWith('favoris') ||
    name.startsWith('notes') ||
    name.startsWith('pierres demandées') ||
    name.startsWith('proposer') ||
    name == 'recherche sans résultat' ||
    name == 'choisir une pierre' ||
    name == 'comparer, choisir' ||
    name == 'écrire une note' ||
    name == 'dire son ressenti' ||
    name == 'brouillon gardé' ||
    name == 'pierres de la même famille';

/// À contrôler aussi sur un écran large, où ils se rangent autrement.
const _wideScreens = {
  'liste des pierres',
  'liste, recherche ouverte',
  'liste triée par ressentis',
  'liste filtrée',
  'fiche, Ressentis',
  'fiche, mot touché',
  'fiche, Résumé',
  'pierres de la même famille',
  'fiche, Histoires',
  'fiche, Photos',
  'fiche, Sources',
  'fiche hors connexion',
  'comparer, choisir',
  'comparer',
  'accueil',
  'accueil, nouvelles pierres',
  'favoris',
  'favoris qui reviennent',
  'notes',
  'notes, recherche',
  'écrire une note',
  'choisir une pierre',
  'dire son ressenti',
  'proposer une correction',
  'proposer une photo',
  'chercher par ressenti, mot choisi',
  'pierres demandées',
  'recherche sans résultat',
  'mes ressentis',
  'sauver ses notes',
  'à propos',
};

/// Coupés exprès, et lisibles en entier en ouvrant la pierre ou la note.
const _shortened = {'Une pierre d’exemple', 'Ma note sur le rubis'};

Future<void> _searchNotes(WidgetTester tester, String query) async {
  await locator<NoteRepository>().save(text: 'Une autre note');
  await _go(tester, RoutesNames.notes);
  await tester.enterText(find.byType(TextField), query);
}

Future<void> _start(WidgetTester tester, Size size, double scale) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    DefaultAssetBundle(bundle: WhitePhotos(), child: const MyApp()),
  );
  await _settle(tester);
}

/// Attend aussi les images, que l'horloge des tests n'avance pas.
Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 30)),
  );
  await tester.pumpAndSettle();
}

Future<void> _go(WidgetTester tester, String route) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(route);
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      100,
      scrollable: _mainScrollable(tester)!,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String tab) async {
  if (find.byType(TabBar).evaluate().isEmpty) {
    await _go(tester, RoutesNames.stone('ruby'));
  }
  await _tap(tester, find.widgetWithText(Tab, tab));
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextField, label);
  await tester.scrollUntilVisible(
    field,
    100,
    scrollable: _mainScrollable(tester)!,
  );
  await tester.enterText(field, text);
}

/// Ce qui défile de haut en bas à l'écran, le plus haut s'il y en a plusieurs.
Finder? _mainScrollable(WidgetTester tester) {
  Finder? tallest;
  var height = 0.0;
  final all = find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );
  for (var i = 0; i < all.evaluate().length; i++) {
    final found = tester.getSize(all.at(i)).height;
    if (found > height) (tallest, height) = (all.at(i), found);
  }
  return tallest;
}

/// Contrôle l'écran ouvert, de haut en bas.
Future<void> _check(
  WidgetTester tester, {
  required bool cropping,
  required bool colors,
}) async {
  final problems = <String>{};
  final titles = <String>{};
  final finder = _mainScrollable(tester);
  final position = finder == null
      ? null
      : tester.state<ScrollableState>(finder).position;
  position?.jumpTo(0);
  for (var step = 0; step < 40; step++) {
    await _settle(tester);
    expect(tester.takeException(), isNull);
    if (colors) problems.addAll(await contrastProblems(tester));
    if (cropping) {
      problems.addAll(
        croppedTexts()
            .where((text) => !_shortened.contains(text))
            .map((text) => 'coupé : « $text »'),
      );
    }
    titles.addAll(headings(tester));
    problems.addAll(buttonProblems(tester));
    if (position == null || position.pixels >= position.maxScrollExtent) break;
    position.jumpTo(
      (position.pixels + position.viewportDimension * 0.7).clamp(
        0,
        position.maxScrollExtent,
      ),
    );
  }
  expect(problems, isEmpty);
  if (find.byType(AlertDialog).evaluate().isEmpty) {
    expect(titles, isNotEmpty, reason: 'aucun titre pour un lecteur d\'écran');
  }
}
