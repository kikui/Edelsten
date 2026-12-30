import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart'
    show FirebaseException, Timestamp;
import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/firebase_feeling_repository.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/firebase_setup.dart';
import 'package:edelsten/locator.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_firestore.dart';

/// La logique du dépôt en ligne, sur une base en mémoire. Les règles ont leurs
/// propres tests, sur l'émulateur : `firebase/firestore.test.js`.
void main() {
  late MemoryFirestore firestore;
  setUp(() => firestore = MemoryFirestore());

  /// L'appli d'une personne ; [signedIn] faux : elle n'a encore rien écrit.
  FirebaseFeelingRepository appOf(String uid, {bool signedIn = true}) {
    final auth = MockFirebaseAuth(
      signedIn: signedIn,
      mockUser: MockUser(uid: uid, isAnonymous: true),
    );
    return FirebaseFeelingRepository(
      OnlineConnection(() async => (firestore: firestore, auth: auth)),
    );
  }

  Future<Feeling> write(
    FirebaseFeelingRepository app,
    Set<FeelingWord> words, {
    String stoneId = 'quartz',
  }) => app.publish(stoneId: stoneId, author: 'Essai', words: words);

  Future<Map<String, Object>> trends([String stoneId = 'quartz']) async {
    final trends = (await appOf('lecteur').getTrends())[stoneId];
    return {
      'people': trends?.people ?? 0,
      for (final word in trends?.words ?? const <WordTrend>[])
        word.word.name: word.people,
      for (final chakra in trends?.chakras ?? const <ChakraTrend>[])
        chakra.chakra.name: chakra.people,
    };
  }

  test('publier, relire, supprimer', () async {
    final ana = appOf('ana', signedIn: false);
    expect(ana.isSample, isFalse);
    expect(await ana.getFeelings('quartz'), isEmpty);
    expect(await ana.getTrends(), isEmpty);

    await ana.publish(
      stoneId: 'quartz',
      author: 'Essai',
      words: {FeelingWord.joie, FeelingWord.calme},
      text: 'Une « nuit » calme',
    );
    final mine = (await ana.getFeelings('quartz')).single;
    expect(mine.mine, isTrue);
    expect(mine.words, [FeelingWord.calme, FeelingWord.joie]);
    expect(mine.text, 'Une « nuit » calme');
    expect(await trends(), {'people': 1, 'calme': 1, 'joie': 1});

    final seen = (await appOf('bob').getFeelings('quartz')).single;
    expect(seen.mine, isFalse);
    expect(seen.author, 'Essai');

    await ana.delete(mine);
    expect(await ana.getFeelings('quartz'), isEmpty);
    expect(await trends(), {'people': 0});
    // Déjà supprimé : rien à refaire.
    await ana.delete(mine);
  });

  test('republier remplace le précédent', () async {
    final ana = appOf('ana');
    await write(ana, {FeelingWord.calme, FeelingWord.joie});
    await write(ana, {FeelingWord.joie, FeelingWord.sommeil});
    expect((await ana.getFeelings('quartz')).single.words, [
      FeelingWord.sommeil,
      FeelingWord.joie,
    ]);
    expect(await trends(), {'people': 1, 'joie': 1, 'sommeil': 1});
  });

  test('un vote par personne, qu\'on peut retirer', () async {
    final feeling = await write(appOf('ana'), {FeelingWord.calme});
    final bob = appOf('bob', signedIn: false);
    await bob.setVote(feeling, voted: true);
    await bob.setVote(feeling, voted: true);
    final seen = (await bob.getFeelings('quartz')).single;
    expect((seen.votes, seen.voted, seen.mine), (1, true, false));
    expect(await trends(), {'people': 2, 'calme': 2});

    await bob.setVote(seen, voted: false);
    expect((await bob.getFeelings('quartz')).single.votes, 0);
    expect(await trends(), {'people': 1, 'calme': 1});
  });

  test('une personne compte une fois par pierre et par mot', () async {
    final first = await write(appOf('ana'), {FeelingWord.calme});
    final second = await write(appOf('bob'), {
      FeelingWord.calme,
      FeelingWord.joie,
    });
    final cleo = appOf('cléo');
    await cleo.setVote(first, voted: true);
    await cleo.setVote(second, voted: true);
    await write(cleo, {FeelingWord.calme, FeelingWord.ancrage});
    expect(await trends(), {'people': 3, 'calme': 3, 'joie': 2, 'ancrage': 1});

    await cleo.setVote(second, voted: false);
    expect(await trends(), {'people': 3, 'calme': 3, 'joie': 1, 'ancrage': 1});
    await write(cleo, {FeelingWord.joie}, stoneId: 'ruby');
    expect(await trends('ruby'), {'people': 1, 'joie': 1});
  });

  test('les chakras, facultatifs, suivent les votes comme les mots', () async {
    final ana = appOf('ana');
    final bob = appOf('bob');
    final feeling = await ana.publish(
      stoneId: 'quartz',
      author: 'Essai',
      words: {FeelingWord.calme},
      chakras: {Chakra.gorge, Chakra.coeur},
    );
    await bob.setVote(feeling, voted: true);
    final seen = (await bob.getFeelings('quartz')).single;
    expect(seen.words, [FeelingWord.calme]);
    expect(seen.chakras, [Chakra.coeur, Chakra.gorge]);
    expect(await trends(), {'people': 2, 'calme': 2, 'coeur': 2, 'gorge': 2});

    // Réécrit sans chakra : le vote de Bob garde les siens.
    await write(ana, {FeelingWord.calme});
    expect(await trends(), {'people': 2, 'calme': 2, 'coeur': 1, 'gorge': 1});
    expect((await ana.getMine()).single.chakras, isEmpty);
    final gone = (await bob.getMine()).single;
    expect(gone.gone, isTrue);
    expect(gone.words, [FeelingWord.calme]);
    expect(gone.chakras, [Chakra.coeur, Chakra.gorge]);
    await bob.setVote(gone, voted: false);
    expect(await trends(), {'people': 1, 'calme': 1});
  });

  test('un ressenti supprimé pendant que je le lis', () async {
    final ana = appOf('ana');
    final bob = appOf('bob');
    final feeling = await write(ana, {FeelingWord.calme});
    await bob.setVote(feeling, voted: true);
    await ana.delete(feeling);
    expect(await trends(), {'people': 1, 'calme': 1});
    await bob.setVote(feeling, voted: false);
    expect(await trends(), {'people': 0});
    await expectLater(
      bob.setVote(feeling, voted: true),
      throwsA(isA<GoneException>()),
    );
  });

  test('signaler en même temps que d\'autres', () async {
    final ref = firestore.doc(
      'stones/quartz/feelings/${(await write(appOf('ana'), {FeelingWord.calme})).id}',
    );
    Future<void> overtake() async {
      final reports = (await ref.get())['reports'] as int;
      await ref.update({'reports': reports + 1, 'hidden': reports + 1 >= 3});
    }

    final bob = appOf('bob');
    final feeling = (await bob.getFeelings('quartz')).single;
    firestore.overtakers.addAll([overtake, overtake]);
    await bob.report(feeling);
    var data = await ref.get();
    expect((data['reports'], data['hidden']), (3, true));

    // Masqué par les autres avant moi : rien à ajouter.
    await ref.update({'reports': 2, 'hidden': false});
    firestore.overtakers.add(overtake);
    await appOf('cléo').report(feeling);
    data = await ref.get();
    expect((data['reports'], data['hidden']), (3, true));

    // Un masqué ne se vote plus, que les règles le montrent ou non.
    for (final denied in [false, true]) {
      firestore.deniesHidden = denied;
      await expectLater(
        appOf('dan').setVote(feeling, voted: true),
        throwsA(isA<GoneException>()),
      );
    }
    firestore.deniesHidden = false;

    // Un vrai refus finit par se dire.
    await ref.update({'reports': 0, 'hidden': false});
    firestore.overtakers.addAll([for (var i = 0; i < 9; i++) () async {}]);
    await expectLater(
      appOf('eve').report(feeling),
      throwsA(isA<FirebaseException>()),
    );
  });

  test('retirer son vote pendant que l\'auteur supprime', () async {
    final ana = appOf('ana');
    final bob = appOf('bob');
    final feeling = await write(ana, {FeelingWord.calme});
    await bob.setVote(feeling, voted: true);
    firestore.overtakers.add(
      () => firestore.doc('stones/quartz/feelings/${feeling.id}').delete(),
    );
    await bob.setVote(feeling, voted: false);
    expect(await bob.getMine(), isEmpty);
    expect(await trends(), {'people': 1, 'calme': 1});
  });

  test('les tendances sont gardées une minute, sauf si j\'écris', () async {
    var now = DateTime(2026);
    final auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'bob', isAnonymous: true),
    );
    final bob = FirebaseFeelingRepository(
      OnlineConnection(() async => (firestore: firestore, auth: auth)),
      now: () => now,
    );
    Future<int?> people() async => (await bob.getTrends())['quartz']?.people;

    final feeling = await write(appOf('ana'), {FeelingWord.calme});
    expect(await people(), 1);
    await write(appOf('cléo'), {FeelingWord.calme});
    expect(await people(), 1);
    await bob.setVote(feeling, voted: true);
    expect(await people(), 3);
    await write(appOf('dan'), {FeelingWord.calme});
    expect(await people(), 3);
    now = now.add(FirebaseFeelingRepository.trendsKept);
    expect(await people(), 4);
  });

  group('les tendances demandées deux fois en même temps', () {
    late CountingConnection connection;
    late FirebaseFeelingRepository bob;
    var broken = false;
    setUp(() {
      broken = false;
      final auth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'bob', isAnonymous: true),
      );
      connection = CountingConnection(
        () async => broken
            ? throw StateError('hors ligne')
            : (firestore: firestore, auth: auth),
      );
      bob = FirebaseFeelingRepository(connection);
    });

    test('ne sont lues qu\'une fois', () async {
      await write(appOf('ana'), {FeelingWord.calme});
      final [first, second] = await Future.wait([
        bob.getTrends(),
        bob.getTrends(),
      ]);
      expect(first['quartz']!.people, 1);
      expect(second, same(first));
      expect(connection.trendsRead, 1);
    });

    test('sont relues si j\'ai écrit entre les deux', () async {
      final feeling = await write(appOf('ana'), {FeelingWord.calme});
      final late = Completer<void>();
      connection.delay = () => late.future;
      final before = bob.getTrends();
      await pumpEventQueue();
      connection.delay = null;
      await bob.setVote(feeling, voted: true);
      expect((await bob.getTrends())['quartz']!.people, 2);
      late.complete();
      expect((await before)['quartz']!.people, 1);
      // La réponse en retard ne remplace pas la nouvelle.
      expect((await bob.getTrends())['quartz']!.people, 2);
      expect(connection.trendsRead, 2);
    });

    test('échouent ensemble, puis se relisent', () async {
      broken = true;
      await Future.wait([
        expectLater(bob.getTrends(), throwsStateError),
        expectLater(bob.getTrends(), throwsStateError),
      ]);
      expect(connection.trendsRead, 1);
      broken = false;
      expect(await bob.getTrends(), isEmpty);
      expect(connection.trendsRead, 2);
    });
  });

  test('on ne supprime pas le ressenti d\'un autre', () async {
    await write(appOf('ana'), {FeelingWord.calme});
    final bob = appOf('bob');
    final feeling = (await bob.getFeelings('quartz')).single;
    await expectLater(bob.delete(feeling), throwsStateError);
    expect(await bob.getFeelings('quartz'), hasLength(1));
  });

  test('signalé par trois personnes, il est masqué pour tous', () async {
    final ana = appOf('ana');
    final feeling = await write(ana, {FeelingWord.calme});
    final bob = appOf('bob', signedIn: false);
    await bob.report(feeling);
    await bob.report(feeling);
    expect(await bob.getFeelings('quartz'), isEmpty);
    // Une seule personne, même en insistant : les autres le voient toujours.
    await appOf('cléo').report(feeling);
    expect(await appOf('dan').getFeelings('quartz'), hasLength(1));

    await appOf('dan').report(feeling);
    expect(await appOf('eve').getFeelings('quartz'), isEmpty);
    // Une page restée ouverte : il est déjà masqué, rien ne change.
    firestore.deniesHidden = true;
    await appOf('eve').report(feeling);
    firestore.deniesHidden = false;
    final data = await firestore
        .doc('stones/quartz/feelings/${feeling.id}')
        .get();
    expect((data['reports'], data['hidden']), (3, true));
    // Ses mots comptent encore, et son auteur peut le supprimer.
    expect(await trends(), {'people': 1, 'calme': 1});
    final mine = (await ana.getFeelings('quartz')).single;
    expect((mine.mine, mine.hidden), (true, true));
    await ana.delete(mine);
    expect(await trends(), {'people': 0});
  });

  test('mes signalements survivent à mes votes et à mes ressentis', () async {
    final bad = await write(appOf('ana'), {FeelingWord.calme});
    final good = await write(appOf('bob'), {FeelingWord.joie});
    final cleo = appOf('cléo');
    await cleo.report(bad);
    Future<void> stillReported() async => expect(
      (await cleo.getFeelings('quartz')).map((feeling) => feeling.id),
      isNot(contains(bad.id)),
    );
    await cleo.setVote(good, voted: true);
    await stillReported();
    final mine = await write(cleo, {FeelingWord.courage});
    await stillReported();
    await cleo.delete(mine);
    await stillReported();
    expect(await trends(), {'people': 3, 'calme': 1, 'joie': 2});
  });

  test('mes ressentis et mes votes, sur toutes les pierres', () async {
    final ana = appOf('ana');
    final bob = appOf('bob');
    expect(await appOf('eve', signedIn: false).getMine(), isEmpty);
    final voted = await write(ana, {FeelingWord.calme});
    final mine = await write(bob, {FeelingWord.joie});
    final other = await write(ana, {FeelingWord.courage}, stoneId: 'ruby');
    await bob.setVote(voted, voted: true);
    await bob.setVote(other, voted: true);

    Future<Map<String, Feeling>> found() async => {
      for (final feeling in await bob.getMine()) feeling.id: feeling,
    };
    var all = await found();
    expect(all.keys, unorderedEquals([voted.id, mine.id, other.id]));
    expect((all[mine.id]!.mine, all[mine.id]!.voted), (true, false));
    expect((all[voted.id]!.mine, all[voted.id]!.voted), (false, true));
    expect(all[other.id]!.stoneId, 'ruby');
    expect(await ana.getMine(), hasLength(2));

    // Signalé par moi, ou supprimé par son auteur : mon vote se retire encore.
    await bob.report(voted);
    await ana.delete(other);
    all = await found();
    expect((all[voted.id]!.gone, all[voted.id]!.author), (true, ''));
    expect(all[other.id]!.gone, isTrue);
    expect(all[other.id]!.words, [FeelingWord.courage]);
    expect(all[mine.id]!.gone, isFalse);

    await bob.delete(all[mine.id]!);
    await bob.setVote(all[voted.id]!, voted: false);
    await bob.setVote(all[other.id]!, voted: false);
    expect(await bob.getMine(), isEmpty);
    expect(await trends(), {'people': 1, 'calme': 1});
    expect(await trends('ruby'), {'people': 0});
  });

  test('masqué par d\'autres, seul son auteur en relit le texte', () async {
    final ana = appOf('ana');
    final bob = appOf('bob');
    final feeling = await write(ana, {FeelingWord.calme});
    await bob.setVote(feeling, voted: true);
    for (final uid in ['cléo', 'dan', 'eve']) {
      await appOf(uid).report(feeling);
    }
    expect((await bob.getMine()).single.gone, isTrue);
    final mine = (await ana.getMine()).single;
    expect((mine.gone, mine.hidden, mine.votes), (false, true, 1));
  });

  test('on ne signale pas le sien, ni un ressenti supprimé', () async {
    final ana = appOf('ana');
    final feeling = await write(ana, {FeelingWord.calme});
    await expectLater(ana.report(feeling), throwsStateError);
    await ana.delete(feeling);
    await appOf('bob').report(feeling);
    expect(await trends(), {'people': 0});
  });

  test('sans mot, rien n\'est publié', () async {
    await expectLater(write(appOf('ana'), {}), throwsArgumentError);
    expect(await trends(), {'people': 0});
  });

  test('peu de lectures, mais le mien et les nouveaux y sont', () async {
    final all = firestore.collection('stones/quartz/feelings');
    Future<void> add(String id, {required int votes, required int day}) =>
        all.doc(id).set({
          'author': 'Essai',
          'words': ['calme'],
          'text': '',
          'date': DateTime(2026, 1, day),
          'votes': votes,
          'reports': 0,
          'hidden': false,
        });
    for (var i = 0; i < 40; i++) {
      await add('voté$i', votes: 5 + i, day: 10);
    }
    await add('nouveau', votes: 0, day: 20);
    await add('mien', votes: 0, day: 1);
    // Écrit par une version future de l'appli.
    await all.doc('inconnu').set({
      'author': 'Essai',
      'words': ['futur'],
      'text': '',
      'date': DateTime(2026, 1, 30),
      'votes': 99,
      'reports': 0,
      'hidden': false,
    });
    await firestore.doc('stones/quartz/voices/ana').set({
      'choices': {'mien': 'calme'},
      'mine': 'mien',
    });

    final feelings = await appOf('ana').getFeelings('quartz');
    final ids = {for (final feeling in feelings) feeling.id};
    expect(ids, containsAll(['voté39', 'nouveau', 'mien']));
    expect(ids, isNot(contains('inconnu')));
    expect(ids, hasLength(feelings.length));
    expect(ids.length, lessThanOrEqualTo(31));
    expect(feelings.singleWhere((feeling) => feeling.mine).id, 'mien');
  });

  group('la suite, à la demande', () {
    /// [count] ressentis : « r0 » n'a aucun vote et est le dernier écrit.
    Future<void> fill(
      int count, {
      Map<int, List<String>> words = const {},
      Map<int, List<String>> chakras = const {},
    }) async {
      for (var i = 0; i < count; i++) {
        await firestore.doc('stones/quartz/feelings/r$i').set({
          'author': 'Essai',
          'words': words[i] ?? ['calme'],
          'chakras': ?chakras[i],
          'text': '',
          'date': DateTime(2026, 6).subtract(Duration(days: i)),
          'votes': i,
          'reports': 0,
          'hidden': false,
        });
      }
    }

    Future<List<String>> more(
      FirebaseFeelingRepository app, [
      Enum? about,
    ]) async => [
      for (final feeling in await app.getMore('quartz', about: about))
        feeling.id,
    ];

    test('moins de 20 : tout est lu, rien à demander', () async {
      await fill(19);
      final ana = appOf('ana');
      expect(ana.mayHaveMore('quartz'), isFalse);
      expect(await ana.getFeelings('quartz'), hasLength(19));
      expect(ana.mayHaveMore('quartz'), isFalse);
      expect(ana.mayHaveMore('quartz', about: FeelingWord.calme), isFalse);
      expect(await more(ana), isEmpty);
    });

    test('page après page, chacun une fois, jusqu\'au dernier', () async {
      await fill(45);
      final ana = appOf('ana');
      final read = [
        for (final feeling in await ana.getFeelings('quartz')) feeling.id,
      ];
      expect(read, hasLength(30));
      expect(ana.mayHaveMore('quartz'), isTrue);
      final pages = [await more(ana), await more(ana)];
      expect(pages.first, [for (var i = 24; i >= 15; i--) 'r$i']);
      expect(pages.last, [for (var i = 14; i >= 10; i--) 'r$i']);
      // La page suivante n'a que des derniers écrits, déjà lus.
      expect(await more(ana), isEmpty);
      expect(ana.mayHaveMore('quartz'), isFalse);
      expect({...read, ...pages.first, ...pages.last}, hasLength(45));
      // Rouverte, la pierre repart du début.
      expect(await ana.getFeelings('quartz'), hasLength(30));
      expect(await more(ana), pages.first);
    });

    test('un mot ou un chakra : seulement ceux qui en parlent', () async {
      await fill(
        60,
        words: {
          for (final i in [55, 30, 12, 5]) i: ['sommeil'],
        },
        chakras: {
          20: ['coeur'],
        },
      );
      final ana = appOf('ana');
      await ana.getFeelings('quartz');
      // Le 55 est parmi les plus votés, le 5 parmi les derniers.
      expect(await more(ana, FeelingWord.sommeil), ['r30', 'r12']);
      expect(ana.mayHaveMore('quartz', about: FeelingWord.sommeil), isFalse);
      expect(ana.mayHaveMore('quartz'), isTrue);
      // Aucun déjà lu n'en parle : la recherche part du plus voté.
      expect(await more(ana, Chakra.coeur), ['r20']);
      // Sans choix, ils ne reviennent pas.
      expect(await more(ana), [for (var i = 39; i >= 31; i--) 'r$i']);
      expect(await more(ana, FeelingWord.calme), [
        // Le 20, lu pour son chakra, compte dans la page sans se répéter.
        for (var i = 29; i >= 21; i--) 'r$i',
      ]);
    });

    test('ni signalé, ni masqué, ni le mien en double', () async {
      await fill(45);
      final ana = appOf('ana');
      await firestore.doc('stones/quartz/feelings/r24').update({
        'hidden': true,
      });
      final read = await ana.getFeelings('quartz');
      await ana.report(read.firstWhere((feeling) => feeling.id == 'r3'));
      final mine = await write(ana, {FeelingWord.calme});
      final rest = <String>[];
      while (ana.mayHaveMore('quartz')) {
        rest.addAll(await more(ana));
      }
      expect(rest, [for (var i = 23; i >= 10; i--) 'r$i']);
      expect(rest, isNot(contains(mine.id)));
    });

    test('ma voix y est, sans la relire', () async {
      await fill(45);
      await firestore.doc('stones/quartz/voices/ana').set({
        'uid': 'ana',
        'choices': {'r20': 'calme'},
        'reported': ['r22'],
      });
      final ana = appOf('ana');
      await ana.getFeelings('quartz');
      final page = await ana.getMore('quartz');
      expect(
        [
          for (final feeling in page)
            if (feeling.voted) feeling.id,
        ],
        ['r20'],
      );
      expect(page.map((feeling) => feeling.id), isNot(contains('r22')));
    });
  });

  group('les derniers, sur toutes les pierres', () {
    Future<void> date(Feeling feeling, int day) => firestore
        .doc('stones/${feeling.stoneId}/feelings/${feeling.id}')
        .update({'date': Timestamp.fromDate(DateTime(2026, 1, day))});

    Future<List<String>> latest(FirebaseFeelingRepository app) async => [
      for (final feeling in await app.getLatest()) feeling.id,
    ];

    test('du plus récent au plus ancien, avec le mien et ma voix', () async {
      final ana = appOf('ana');
      final old = await write(ana, {FeelingWord.calme});
      final recent = await write(ana, {FeelingWord.joie}, stoneId: 'ruby');
      final masked = await write(ana, {FeelingWord.joie}, stoneId: 'opal');
      await date(old, 1);
      await date(recent, 2);
      await date(masked, 3);
      for (final uid in ['cléo', 'dan', 'eve']) {
        await appOf(uid).report(masked);
      }
      expect(await latest(appOf('zoé', signedIn: false)), [recent.id, old.id]);
      await appOf('bob').setVote(old, voted: true);
      final [first, second] = await appOf('bob').getLatest();
      expect((first.stoneId, first.voted, first.votes), ('ruby', false, 0));
      expect((second.stoneId, second.voted, second.votes), ('quartz', true, 1));
      expect((await ana.getLatest()).every((one) => one.mine), isTrue);

      await appOf('bob').report(recent);
      expect(await latest(appOf('bob')), [old.id]);
    });

    test('six au plus, et rien si personne n\'a écrit', () async {
      expect(await latest(appOf('bob')), isEmpty);
      for (var i = 0; i < 8; i++) {
        await date(await write(appOf('uid$i'), {FeelingWord.calme}), i + 1);
      }
      expect(await latest(appOf('bob')), hasLength(6));
    });

    test('gardés dix minutes, mais ce que je fais s\'y voit', () async {
      var now = DateTime(2026);
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'bob', isAnonymous: true),
      );
      final bob = FirebaseFeelingRepository(
        OnlineConnection(() async => (firestore: firestore, auth: auth)),
        now: () => now,
      );
      final first = await write(appOf('ana'), {FeelingWord.calme});
      final second = await write(appOf('cléo'), {FeelingWord.calme});
      final third = await write(appOf('dan'), {FeelingWord.calme});
      await date(first, 3);
      await date(second, 2);
      await date(third, 1);
      expect(await latest(bob), [first.id, second.id, third.id]);
      final unseen = await write(appOf('eve'), {FeelingWord.joie});

      await bob.setVote(first, voted: true);
      var voted = (await bob.getLatest()).first;
      expect((voted.id, voted.voted, voted.votes), (first.id, true, 1));
      await bob.setVote(first, voted: false);
      voted = (await bob.getLatest()).first;
      expect((voted.voted, voted.votes), (false, 0));
      await bob.report(second);
      expect(await latest(bob), [first.id, third.id]);

      final mine = await write(bob, {FeelingWord.joie});
      expect(await latest(bob), [mine.id, first.id, third.id]);
      // Réécrit : il remplace le précédent, sur cette pierre seulement.
      final again = await write(bob, {FeelingWord.calme});
      final ruby = await write(bob, {FeelingWord.calme}, stoneId: 'ruby');
      expect(await latest(bob), [ruby.id, again.id, first.id, third.id]);
      await bob.delete(again);
      expect(await latest(bob), [ruby.id, first.id, third.id]);

      await appOf('ana').delete(first);
      await expectLater(
        bob.setVote(first, voted: true),
        throwsA(isA<GoneException>()),
      );
      expect(await latest(bob), [ruby.id, third.id]);

      now = now.add(FirebaseFeelingRepository.latestKept);
      expect(
        await latest(bob),
        unorderedEquals([ruby.id, unseen.id, third.id]),
      );
    });
  });

  test('une connexion ratée est réessayée', () async {
    var tries = 0;
    final app = FirebaseFeelingRepository(
      OnlineConnection(
        () async => ++tries == 1
            ? throw StateError('hors ligne')
            : (firestore: firestore, auth: MockFirebaseAuth()),
      ),
    );
    await expectLater(app.getTrends(), throwsStateError);
    expect(await app.getTrends(), isEmpty);
    expect(await app.getFeelings('quartz'), isEmpty);
    expect(tries, 2);
  });

  group('configuration', () {
    const full = {'FIREBASE_API_KEY': 'a', 'FIREBASE_PROJECT_ID': 'b'};

    test('absente : la communauté d\'exemple', () async {
      expect(onlineConnection(), isNull);
      setupLocator();
      expect(locator<FeelingRepository>(), isA<SampleFeelingRepository>());
      await locator.reset();
    });

    test('complète : la version en ligne, sans rien contacter', () {
      expect(onlineConnection(config: full), isA<OnlineConnection>());
    });

    test('à moitié remplie : une erreur qui dit ce qui manque', () {
      expect(
        () => onlineConnection(config: {...full, 'FIREBASE_API_KEY': ''}),
        throwsA(
          isStateError.having(
            (error) => error.message,
            'message',
            contains('FIREBASE_API_KEY'),
          ),
        ),
      );
    });
  });

  group('firebase/firestore.rules suit l\'appli', () {
    final rules = File('firebase/firestore.rules').readAsStringSync();

    test('mêmes pierres que le catalogue', () {
      final stones = jsonDecode(
        File('assets/data/stones.json').readAsStringSync(),
      ) as List;
      final known = RegExp(r"'\^\((.*)\)\$'").firstMatch(rules)!.group(1)!;
      expect(known.split('|').toSet(), {
        for (final stone in stones) (stone as Map)['id'],
      });
    });

    test('mêmes mots et mêmes chakras que les listes communes', () {
      Set<String?> list(String function) => {
        for (final match in RegExp("'([a-z]+)'").allMatches(
          RegExp('function $function\\(\\) \\{\\s*return \\[(.*)\\];')
              .firstMatch(rules)!
              .group(1)!,
        ))
          match[1],
      };
      final words = {for (final word in FeelingWord.values) word.name};
      final chakras = {for (final chakra in Chakra.values) chakra.name};
      expect(list('allWords'), words);
      expect(list('allChakras'), chakras);
      // Comptés au même endroit : un nom commun mélangerait les deux.
      expect(words.intersection(chakras), isEmpty);
      for (final set in ['added', 'removed']) {
        final counted = RegExp(
          "\\(!\\('([a-z]+)' in $set\\) \\|\\| new\\.\\1 == ",
        ).allMatches(rules);
        expect({for (final match in counted) match[1]}, {...words, ...chakras});
      }
    });

    test('les index qui retrouvent mes voix et mes avis sont à publier', () {
      final overrides =
          (jsonDecode(
                File('firebase/firestore.indexes.json').readAsStringSync(),
              ) as Map)['fieldOverrides']
              as List;
      expect(overrides, [
        for (final group in ['voices', 'reviews'])
          {
            'collectionGroup': group,
            'fieldPath': 'uid',
            'indexes': [
              {'order': 'ASCENDING', 'queryScope': 'COLLECTION_GROUP'},
            ],
          },
      ]);
    });

    test('même nombre de signalements', () {
      expect(rules, contains('.reports >= ${Feeling.maxReports})'));
    });

    test('listes assez longues pour l\'appli', () {
      for (final (path, asked) in [
        ('match /feelings/', FeelingRepository.mostVoted),
        ('match /feelings/', FeelingRepository.mostRecent),
        ('match /feelings/', FeelingRepository.page),
        ('/{path=**}/feelings/', FeelingRepository.maxLatest),
      ]) {
        final rule = rules.substring(rules.indexOf(path));
        final limit = RegExp(r'query\.limit <= (\d+)').firstMatch(rule)!;
        expect(asked, lessThanOrEqualTo(int.parse(limit.group(1)!)));
      }
    });

    test('les index des listes sont à publier', () {
      final indexes =
          (jsonDecode(
                File('firebase/firestore.indexes.json').readAsStringSync(),
              ) as Map)['indexes']
              as List;
      expect(
        [
          for (final index in indexes.cast<Map>())
            if (index['collectionGroup'] == 'feelings')
              [
                index['queryScope'],
                for (final field in index['fields'] as List)
                  (field as Map).values.join(' '),
              ],
        ],
        [
          ['COLLECTION', 'hidden ASCENDING', 'votes DESCENDING'],
          ['COLLECTION', 'hidden ASCENDING', 'date DESCENDING'],
          // La suite, pour une tendance touchée.
          [
            'COLLECTION',
            'hidden ASCENDING',
            'words CONTAINS',
            'votes DESCENDING',
          ],
          [
            'COLLECTION',
            'hidden ASCENDING',
            'chakras CONTAINS',
            'votes DESCENDING',
          ],
          // Sur l'accueil.
          ['COLLECTION_GROUP', 'hidden ASCENDING', 'date DESCENDING'],
        ],
      );
    });
  });
}
