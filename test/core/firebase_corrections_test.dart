import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:edelsten/core/commons_file.dart';
import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:edelsten/core/repositories/firebase_correction_repository.dart';
import 'package:edelsten/core/repositories/firebase_feeling_repository.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:edelsten/core/source_url.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_firestore.dart';

/// Les règles ont leurs propres tests : `firebase/corrections.test.js`.
void main() {
  late MemoryFirestore firestore;
  setUp(() => firestore = MemoryFirestore());

  OnlineConnection connectionOf(String uid, {bool signedIn = true}) {
    final auth = MockFirebaseAuth(
      signedIn: signedIn,
      mockUser: MockUser(uid: uid, isAnonymous: true),
    );
    return OnlineConnection(() async => (firestore: firestore, auth: auth));
  }

  var now = DateTime(2026);

  FirebaseCorrectionRepository appOf(String uid, {bool signedIn = true}) =>
      FirebaseCorrectionRepository(
        connectionOf(uid, signedIn: signedIn),
        now: () => now,
      );

  Future<Correction> propose(
    FirebaseCorrectionRepository app, {
    StoneField field = StoneField.hardness,
    String stoneId = 'quartz',
  }) => app.propose(
    stoneId: stoneId,
    field: field,
    value: '7',
    source: 'https://fr.wikipedia.org/wiki/Quartz',
    author: 'Essai',
  );

  Future<Correction> only(FirebaseCorrectionRepository app) async =>
      (await app.getCorrections('quartz')).single;

  test('proposer, relire, supprimer', () async {
    final ana = appOf('ana', signedIn: false);
    expect(ana.isSample, isFalse);
    expect(await ana.getCorrections('quartz'), isEmpty);
    await propose(ana);
    final mine = await only(ana);
    expect((mine.mine, mine.value, mine.approvals), (true, '7', 0));
    expect(mine.source, 'https://fr.wikipedia.org/wiki/Quartz');
    expect((await only(appOf('bob'))).mine, isFalse);

    await expectLater(propose(ana), throwsStateError);
    await propose(ana, field: StoneField.colors);
    expect(await ana.getCorrections('quartz'), hasLength(2));
    await ana.delete(mine);
    expect((await only(ana)).field, StoneField.colors);
    // Déjà supprimée : rien à refaire.
    await ana.delete(mine);
    await propose(ana);
  });

  test('une photo : même chemin, avec sa licence', () async {
    final ana = appOf('ana');
    Future<Correction> photo() => ana.propose(
      stoneId: 'quartz',
      field: StoneField.picture,
      value: 'Une photographe',
      source: 'https://commons.wikimedia.org/wiki/File:Quartz.jpg',
      license: 'CC BY 4.0',
      author: 'Essai',
    );
    await photo();
    await expectLater(photo(), throwsStateError);
    await propose(ana);
    final bob = appOf('bob');
    final seen = (await bob.getCorrections('quartz'))
        .singleWhere((correction) => correction.isPicture);
    expect((seen.value, seen.license), ('Une photographe', 'CC BY 4.0'));
    await bob.setApproval(seen, approved: true);
    expect(
      (await bob.getMine()).single.withApproval(false).license,
      'CC BY 4.0',
    );
    // Une donnée n'a pas de licence : les règles la refuseraient.
    final docs = await firestore.collection('stones/quartz/corrections').get();
    expect(
      docs.docs.where((doc) => doc.data().containsKey('license')),
      hasLength(1),
    );
  });

  test('trois approbations la montrent sur la fiche', () async {
    final correction = await propose(appOf('ana'));
    for (final uid in ['bob', 'cléo', 'dan']) {
      expect((await only(appOf(uid))).adopted, isFalse);
      await appOf(uid).setApproval(correction, approved: true);
      await appOf(uid).setApproval(correction, approved: true);
    }
    final bob = appOf('bob');
    final seen = await only(bob);
    expect((seen.approvals, seen.approved, seen.adopted), (3, true, true));
    await bob.setApproval(seen, approved: false);
    expect((await only(bob)).approvals, 2);
  });

  test(
    'ni approuver, ni signaler la mienne ; ni supprimer une autre',
    () async {
      final ana = appOf('ana');
      final mine = await propose(ana);
      await expectLater(
        ana.setApproval(mine, approved: true),
        throwsStateError,
      );
      await expectLater(ana.report(mine), throwsStateError);
      final bob = appOf('bob');
      await expectLater(bob.delete(await only(bob)), throwsStateError);
      expect((await only(ana)).approvals, 0);
    },
  );

  test('signalée par trois personnes, seul son auteur la voit', () async {
    final ana = appOf('ana');
    final correction = await propose(ana);
    final bob = appOf('bob');
    await bob.setApproval(correction, approved: true);
    await bob.report(correction);
    await bob.report(correction);
    expect(await bob.getCorrections('quartz'), isEmpty);
    await appOf('cléo').report(correction);
    expect(await appOf('dan').getCorrections('quartz'), hasLength(1));
    await appOf('dan').report(correction);
    expect(await appOf('eve').getCorrections('quartz'), isEmpty);
    firestore.deniesHidden = true;
    await appOf('eve').report(correction);
    firestore.deniesHidden = false;
    final mine = await only(ana);
    expect((mine.mine, mine.hidden), (true, true));
    await ana.delete(mine);
    expect(await ana.getCorrections('quartz'), isEmpty);
  });

  test('supprimée pendant que je la lis', () async {
    final ana = appOf('ana');
    final bob = appOf('bob');
    final correction = await propose(ana);
    await bob.setApproval(correction, approved: true);
    await ana.delete(correction);
    await bob.setApproval(correction, approved: false);
    await expectLater(
      bob.setApproval(correction, approved: true),
      throwsA(isA<GoneException>()),
    );
    await bob.report(correction);
  });

  test('signaler en même temps qu\'un autre', () async {
    final correction = await propose(appOf('ana'));
    final ref = firestore.doc('stones/quartz/corrections/${correction.id}');
    firestore.overtakers.add(() => ref.update({'reports': 1}));
    await appOf('bob').report(correction);
    expect((await ref.get())['reports'], 2);

    final bob = appOf('bob');
    final cleo = appOf('cléo');
    await cleo.setApproval(correction, approved: true);
    firestore.overtakers.add(ref.delete);
    await cleo.setApproval(correction, approved: false);
    expect(await cleo.getMine(), isEmpty);
    await bob.report(correction);
  });

  test('les miennes et mes approbations, sur toutes les pierres', () async {
    final [ana, bob] = [appOf('ana'), appOf('bob')];
    expect(await appOf('eve', signedIn: false).getMine(), isEmpty);
    final mine = await propose(bob);
    final kept = await propose(ana);
    final deleted = await propose(ana, stoneId: 'ruby');
    final reported = await propose(ana, field: StoneField.colors);
    final masked = await propose(ana, field: StoneField.group);
    for (final other in [kept, deleted, reported, masked]) {
      await bob.setApproval(other, approved: true);
    }
    await bob.report(reported);
    await ana.delete(deleted);
    for (final uid in ['cléo', 'dan', 'eve']) {
      await appOf(uid).report(masked);
    }

    final found = {
      for (final correction in await bob.getMine()) correction.id: correction,
    };
    expect(found, hasLength(5));
    expect((found[mine.id]!.mine, found[mine.id]!.approved), (true, false));
    expect((found[kept.id]!.approvals, found[kept.id]!.gone), (1, false));
    for (final other in [deleted, reported, masked]) {
      expect((found[other.id]!.gone, found[other.id]!.value), (true, ''));
    }
    expect(found[deleted.id]!.stoneId, 'ruby');
    // Son auteur relit la sienne, même masquée ; un simple signalement n'est pas
    // à retrouver.
    final anas = await ana.getMine();
    expect(anas, hasLength(3));
    expect(anas.singleWhere((c) => c.hidden).id, masked.id);
    expect(await appOf('dan').getMine(), isEmpty);

    await bob.delete(found[mine.id]!);
    for (final other in [kept, deleted, reported, masked]) {
      await bob.setApproval(found[other.id]!, approved: false);
    }
    expect(await bob.getMine(), isEmpty);
    expect((await ana.getMine()).map((correction) => correction.approvals), [
      0,
      0,
      0,
    ]);
  });

  group('à approuver, sur toutes les pierres', () {
    Future<List<String>> pending(
      FirebaseCorrectionRepository app, {
      bool older = false,
    }) async => [
      for (final correction in (await app.getPending(older: older)).corrections)
        correction.id,
    ];

    /// Celles d'Ana, de la plus ancienne à la plus récente.
    Future<List<Correction>> anas(List<(String, StoneField)> targets) async {
      final ana = appOf('ana');
      final proposed = <Correction>[];
      for (final (day, (stoneId, field)) in targets.indexed) {
        final correction = await propose(ana, stoneId: stoneId, field: field);
        await firestore
            .doc('stones/$stoneId/corrections/${correction.id}')
            .update({'date': Timestamp.fromDate(DateTime(2026, 1, day + 1))});
        proposed.add(correction);
      }
      return proposed;
    }

    test('les plus récentes, sans les miennes ni celles traitées', () async {
      final [old, recent, adopted, masked] = await anas([
        ('quartz', StoneField.hardness),
        ('ruby', StoneField.hardness),
        ('ruby', StoneField.colors),
        ('ruby', StoneField.group),
      ]);
      for (final uid in ['cléo', 'dan', 'eve']) {
        await appOf(uid).setApproval(adopted, approved: true);
        await appOf(uid).report(masked);
      }
      expect(await pending(appOf('ana')), isEmpty);
      expect(await pending(appOf('zoé', signedIn: false)), [recent.id, old.id]);
      final read = (await appOf('bob').getPending()).corrections;
      expect(read.map((correction) => correction.stoneId), ['ruby', 'quartz']);

      await appOf('bob').setApproval(recent, approved: true);
      expect(await pending(appOf('bob')), [old.id]);
      await appOf('bob').report(old);
      expect(await pending(appOf('bob')), isEmpty);
      expect(await pending(appOf('cléo')), [recent.id, old.id]);
    });

    test('dix au plus', () async {
      await anas([
        for (final stoneId in ['quartz', 'ruby'])
          for (final field in StoneField.facts.take(6)) (stoneId, field),
      ]);
      expect(await pending(appOf('bob')), hasLength(10));
    });

    /// Vingt-quatre, de la plus récente à la plus ancienne.
    Future<List<Correction>> many() async => (await anas([
      for (final stoneId in ['quartz', 'ruby', 'emerald', 'amethyst'])
        for (final field in StoneField.facts.take(6)) (stoneId, field),
    ])).reversed.toList();

    test('les plus anciennes, dix par dix, à la demande', () async {
      final all = await many();
      final bob = appOf('bob');
      final first = await bob.getPending();
      expect(first.corrections, hasLength(10));
      expect(first.more, isTrue);
      final second = await bob.getPending(older: true);
      expect(
        [for (final correction in second.corrections) correction.id],
        [for (final correction in all.take(20)) correction.id],
      );
      expect(second.more, isTrue);
      // Au retour sur l'accueil, elles y sont encore.
      expect(await pending(bob), hasLength(20));
      final third = await bob.getPending(older: true);
      expect(third.corrections, hasLength(24));
      expect(third.more, isFalse);
      expect(await pending(bob, older: true), hasLength(24));
    });

    test('mon avis déjà donné sur les dix dernières', () async {
      final all = await many();
      final bob = appOf('bob');
      for (final correction in all.take(10)) {
        await bob.setApproval(correction, approved: true);
      }
      // Donné avant d'ouvrir l'appli, puis entre deux lectures.
      final reopened = appOf('bob');
      final first = await reopened.getPending();
      expect(first.corrections, isEmpty);
      expect(first.more, isTrue);
      await reopened.setApproval(all[11], approved: true);
      await reopened.report(all[12]);
      expect(await pending(reopened, older: true), [
        for (final (index, correction) in all.take(20).indexed)
          if (index == 10 || index > 12) correction.id,
      ]);
    });

    test('les plus anciennes restent dix minutes de plus', () async {
      await many();
      final bob = appOf('bob');
      await bob.getPending();
      now = now.add(const Duration(minutes: 9));
      expect(await pending(bob, older: true), hasLength(20));
      now = now.add(const Duration(minutes: 9));
      expect(await pending(bob), hasLength(20));
      now = now.add(const Duration(minutes: 1));
      expect(await pending(bob), hasLength(10));
      // L'écran resté ouvert plus longtemps continue où il en était.
      now = now.add(const Duration(hours: 1));
      expect(await pending(bob, older: true), hasLength(20));
    });

    test('un échec ne perd pas la place', () async {
      final all = await many();
      final bob = appOf('bob');
      await bob.getPending();
      // La liste arrive, pas mes avis sur ses pierres.
      firestore.documentsFail = true;
      await expectLater(bob.getPending(older: true), throwsStateError);
      firestore.documentsFail = false;
      expect(await pending(bob, older: true), [
        for (final correction in all.take(20)) correction.id,
      ]);
    });

    test('gardées dix minutes, mais mes avis comptent tout de suite', () async {
      final [first, second] = await anas([
        ('quartz', StoneField.hardness),
        ('ruby', StoneField.hardness),
      ]);
      final bob = appOf('bob');
      expect(await pending(bob), [second.id, first.id]);
      final [third] = await anas([('ruby', StoneField.group)]);
      expect(await pending(bob), [second.id, first.id]);
      await bob.setApproval(second, approved: true);
      expect(await pending(bob), [first.id]);
      // Retirée, elle attend de nouveau : tout est relu.
      await bob.setApproval(second, approved: false);
      expect(
        await pending(bob),
        unorderedEquals([first.id, second.id, third.id]),
      );
      await bob.report(first);
      expect(await pending(bob), isNot(contains(first.id)));

      await appOf('ana').delete(third);
      expect(await pending(bob), contains(third.id));
      now = now.add(FirebaseCorrectionRepository.pendingKept);
      expect(await pending(bob), [second.id]);
    });
  });

  test('les autres noms approuvés, gardés une heure', () async {
    final ana = appOf('ana');
    Future<Correction> name(String stoneId, String value) => ana.propose(
      stoneId: stoneId,
      field: StoneField.otherNames,
      value: value,
      source: 'https://fr.wikipedia.org/wiki/Quartz',
      author: 'Essai',
    );
    final reader = appOf('eve', signedIn: false);
    Future<List<String>> names(FirebaseCorrectionRepository app) async => [
      for (final name in await app.getAdoptedNames())
        '${name.stoneId} ${name.value}',
    ];
    final quartz = await name('quartz', 'Cristal de roche');
    final ruby = await name('ruby', 'Escarboucle');
    await propose(ana);
    expect(await names(reader), isEmpty);
    for (final uid in ['bob', 'cléo', 'dan']) {
      await appOf(uid).setApproval(quartz, approved: true);
    }
    // Pas relus avant une heure.
    expect(await names(reader), isEmpty);
    now = now.add(FirebaseCorrectionRepository.namesKept);
    expect(await names(reader), ['quartz Cristal de roche']);

    // Ce que je change se relit aussitôt.
    final [bob, cleo] = [appOf('bob'), appOf('cléo')];
    await bob.setApproval(ruby, approved: true);
    await cleo.setApproval(ruby, approved: true);
    final dan = appOf('dan');
    expect(await names(dan), ['quartz Cristal de roche']);
    await dan.setApproval(ruby, approved: true);
    expect(await names(dan), hasLength(2));
    // Signalé, il ne me sert plus à chercher.
    await dan.report(ruby);
    expect(await names(dan), ['quartz Cristal de roche']);
    await ana.delete(quartz);
    expect(await names(ana), ['ruby Escarboucle']);
  });

  test('un seul compte pour les ressentis et les corrections', () async {
    final connection = connectionOf('ana', signedIn: false);
    final [first, second] = await Future.wait([
      connection.signIn(),
      connection.signIn(),
    ]);
    expect(first, second);
    await FirebaseFeelingRepository(
      connection,
    ).publish(stoneId: 'quartz', author: 'Essai', words: {FeelingWord.calme});
    await propose(FirebaseCorrectionRepository(connection));
    for (final path in ['voices', 'reviews']) {
      final docs = await firestore.collection('stones/quartz/$path').get();
      expect(docs.docs.single.id, first);
    }
  });

  group('firebase/ suit l\'appli', () {
    final rules = File('firebase/firestore.rules').readAsStringSync();

    test('mêmes données', () {
      final list = RegExp(r'function allFields\(\) \{\s*return \[(.*)\];')
          .firstMatch(rules)!
          .group(1)!;
      expect(
        [
          for (final match in RegExp("'([a-zA-Z]+)'").allMatches(list))
            match[1],
        ],
        [for (final field in StoneField.values) field.name],
      );
    });

    test('mêmes autres noms', () {
      expect(rules, contains('value.matches("${StoneRequest.pattern}")'));
      expect(rules, contains('value.size() >= ${Correction.minNameLength}'));
      expect(rules, contains('value.size() <= ${Correction.maxNameLength}'));
      expect(
        rules,
        contains(
          'request.query.limit <= ${FirebaseCorrectionRepository.maxNames}',
        ),
      );
    });

    test('mêmes sources', () {
      expect(SourceUrl.pattern, isNot(matches(r"['\\]")));
      expect(rules, contains("url.matches('^${SourceUrl.pattern}\$')"));
      expect(rules, contains('url.size() <= ${Correction.maxSourceLength}'));
    });

    test('mêmes photos', () {
      for (final pattern in [CommonsFile.pattern, CommonsFile.licensePattern]) {
        expect(pattern, isNot(matches(r"['\\]")));
        expect(rules, contains(".matches('^$pattern\$')"));
      }
      expect(
        rules,
        contains('data.source.size() <= ${Correction.maxSourceLength}'),
      );
    });

    test('listes assez longues pour l\'appli', () {
      for (final (path, asked) in [
        ('/{path=**}/corrections/', CorrectionRepository.maxPending),
        ('match /corrections/', FirebaseCorrectionRepository.shown),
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
      List<String> fields(String scope) => [
        for (final index in indexes.cast<Map>())
          if (index['collectionGroup'] == 'corrections' &&
              index['queryScope'] == scope)
            [
              for (final field in index['fields'] as List)
                (field as Map).values.join(' '),
            ].join(', '),
      ];
      // Sur une fiche, puis sur l'accueil et pour les autres noms.
      const shown = 'hidden ASCENDING, approvals DESCENDING, date DESCENDING';
      expect(fields('COLLECTION'), [shown]);
      expect(fields('COLLECTION_GROUP'), [
        shown,
        'field ASCENDING, hidden ASCENDING, approvals DESCENDING',
      ]);
    });
  });
}
