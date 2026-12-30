import 'dart:convert';
import 'dart:io';

import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/firebase_request_repository.dart';
import 'package:edelsten/core/repositories/request_repository.dart';
import 'package:edelsten/core/repositories/sample_request_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:edelsten/locator.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_data.dart';
import '../support/fake_firestore.dart';
import '../support/sample_catalog.dart';
import '../support/sample_requests.dart';

/// Les règles ont leurs propres tests : `firebase/demandes.test.js`.
void main() {
  setUp(useMemoryStore);

  /// Les mêmes que les règles (`firebase/requests.examples.json`).
  final examples = jsonDecode(
    File('firebase/requests.examples.json').readAsStringSync(),
  ) as Map;

  group('un nom', () {
    test('une seule demande par nom, quelle que soit l\'écriture', () {
      for (final MapEntry(key: name, value: id)
          in (examples['names'] as Map).entries) {
        expect(StoneRequest.idOf(name as String), id);
        expect(StoneRequest.problemOf(name), isNull, reason: name);
      }
    });

    test('refusé par l\'appli comme par les règles', () {
      for (final name in (examples['refused'] as List).cast<String>()) {
        expect(
          StoneRequest.problemOf(name) != null ||
              name.length < StoneRequest.minNameLength ||
              name.length > StoneRequest.maxNameLength,
          isTrue,
          reason: name,
        );
      }
    });

    test('mis en forme avant d\'être montré', () {
      expect(StoneRequest.clean('  œil   de faucon '), 'Œil de faucon');
      expect(StoneRequest.clean('SÉRAPHINITE'), 'Séraphinite');
      expect(StoneRequest.clean('pierre d’Eilat'), "Pierre d'Eilat");
      expect(StoneRequest.clean(' '), '');
      // Un accent tapé à part, comme certains claviers le collent.
      expect(StoneRequest.clean('ge\u0301ode'), 'Geode');
    });

    test('les règles suivent l\'appli', () {
      final rules = File('firebase/firestore.rules').readAsStringSync();
      expect(rules, contains('data.name.matches("${StoneRequest.pattern}")'));
      expect(
        rules,
        contains('data.name.size() >= ${StoneRequest.minNameLength}'),
      );
      expect(
        rules,
        contains('data.name.size() <= ${StoneRequest.maxNameLength}'),
      );
      expect(rules, contains('new.size() <= ${StoneRequest.maxSupported}'));
      expect(
        rules,
        contains('request.query.limit <= ${RequestRepository.shown}'),
      );
      final indexes =
          (jsonDecode(
                File('firebase/firestore.indexes.json').readAsStringSync(),
              ) as Map)['indexes']
              as List;
      final index = indexes.cast<Map>().singleWhere(
        (index) => index['collectionGroup'] == 'requests',
      );
      expect(
        [for (final field in index['fields'] as List) field['fieldPath']],
        ['hidden', 'supports', 'date'],
      );
    });
  });

  test(
    'les demandes livrées : des noms permis, absents du catalogue',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final catalog = stonesByRequestId(await StoneRepository().getAllStones());
      final requests = await SampleRequestRepository().getRequests();
      expect(requests, isNotEmpty);
      expect({for (final request in requests) request.id}, hasLength(8));
      for (final request in requests) {
        expect(StoneRequest.problemOf(request.name), isNull);
        expect(StoneRequest.clean(request.name), request.name);
        expect(
          catalog.keys,
          isNot(contains(request.id)),
          reason:
              '« ${request.name} » est au catalogue : à retirer de '
              '${SampleRequestRepository.samplePath}',
        );
      }
    },
  );

  final makers = <String, RequestRepository Function(String uid)>{};
  late MemoryFirestore firestore;
  setUp(() {
    firestore = MemoryFirestore();
    makers['communauté d\'exemple'] = (_) =>
        SampleRequestRepository(bundle: FakeBundle(sampleRequests));
    makers['en ligne'] = (uid) => FirebaseRequestRepository(
      OnlineConnection(
        () async => (
          firestore: firestore,
          auth: MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(uid: uid, isAnonymous: true),
          ),
        ),
      ),
    );
  });

  StoneRequest named(List<StoneRequest> requests, String name) =>
      requests.singleWhere((request) => request.name == name);

  for (final kind in ['communauté d\'exemple', 'en ligne']) {
    group(kind, () {
      test('demander, retrouver, puis retirer', () async {
        final asked = await makers[kind]!('ana').support('Séraphinite');
        expect((asked.supports, asked.supported), (1, true));
        // Une seconde fois, même écrite autrement : rien de plus.
        final again = await makers[kind]!('ana').support('Seraphinite');
        expect((again.name, again.supports), ('Séraphinite', 1));

        final reopened = makers[kind]!('ana');
        expect((await reopened.getMine()).single.name, 'Séraphinite');
        expect(
          named(await reopened.getRequests(), 'Séraphinite').supported,
          isTrue,
        );
        await expectLater(reopened.report(asked), throwsStateError);
        expect(await makers[kind]!('ana').getAsked(), {'seraphinite'});
        await reopened.withdraw(asked);
        await reopened.withdraw(asked);
        expect(await reopened.getMine(), isEmpty);
        expect(await makers[kind]!('ana').getAsked(), isEmpty);
        expect(
          (await makers[kind]!('ana').getRequests()).map((r) => r.name),
          isNot(contains('Séraphinite')),
        );
      });

      test('dix au plus par personne', () async {
        final app = makers[kind]!('ana');
        for (var i = 0; i < StoneRequest.maxSupported; i++) {
          await app.support('Pierre $i');
        }
        await expectLater(app.support('Pierre de trop'), throwsStateError);
        await app.withdraw((await app.getMine()).first);
        await app.support('Pierre de trop');
        expect(await app.getMine(), hasLength(StoneRequest.maxSupported));
      });
    });
  }

  group('communauté d\'exemple seule', () {
    test('mon soutien compte avec ceux des autres', () async {
      final app = makers['communauté d\'exemple']!('');
      final asked = await app.support('œil de faucon');
      expect((asked.name, asked.supports), ('Œil-de-faucon', 5));
      await app.withdraw(asked);
      expect(named(await app.getRequests(), 'Œil-de-faucon').supports, 4);
    });

    test('signalée, elle disparaît et ne se demande plus', () async {
      final app = makers['communauté d\'exemple']!('');
      await app.report(named(await app.getRequests(), 'Lazulite'));
      final reopened = makers['communauté d\'exemple']!('');
      expect(
        (await reopened.getRequests()).map((r) => r.name),
        isNot(contains('Lazulite')),
      );
      await expectLater(
        reopened.support('lazulite'),
        throwsA(isA<GoneException>()),
      );
    });
  });

  group('en ligne seulement', () {
    RequestRepository appOf(String uid) => makers['en ligne']!(uid);

    Future<StoneRequest> only(RequestRepository app) async =>
        (await app.getRequests()).single;

    test('mes demandes se savent sans se connecter', () async {
      await appOf('ana').support('Lazulite');
      final offline = FirebaseRequestRepository(
        OnlineConnection(() => fail('aucune lecture en ligne')),
      );
      expect(await offline.getAsked(), {'lazulite'});
    });

    test('un autre onglet a tout changé : relire l\'écran suffit', () async {
      await appOf('ana').support('Lazulite');
      await SharedPreferencesAsync().remove(FirebaseRequestRepository.askedKey);
      expect(await appOf('ana').getAsked(), isEmpty);
      await appOf('ana').getRequests();
      expect(await appOf('ana').getAsked(), {'lazulite'});
      await SharedPreferencesAsync().remove(FirebaseRequestRepository.askedKey);
      await appOf('ana').getMine();
      expect(await appOf('ana').getAsked(), {'lazulite'});
    });

    test('à plusieurs, puis la dernière personne la supprime', () async {
      final asked = await appOf('ana').support('Lazulite');
      expect((await appOf('bob').support('LAZULITE')).supports, 2);
      expect((await only(appOf('cleo'))).supported, isFalse);
      await appOf('ana').withdraw(asked);
      expect((await only(appOf('bob'))).supports, 1);
      await appOf('bob').withdraw(asked);
      expect((await firestore.collection('requests').get()).docs, isEmpty);
    });

    test('les vingt plus soutenues, et les miennes en plus', () async {
      for (var i = 0; i < 25; i++) {
        await firestore.doc('requests/pierre-$i').set({
          'name': 'Pierre $i',
          'date': DateTime(2026),
          'supports': i + 1,
          'reports': 0,
          'hidden': false,
        });
      }
      await appOf('ana').support('Pierre 0');
      final seen = await appOf('ana').getRequests();
      expect(seen, hasLength(21));
      expect(named(seen, 'Pierre 0').supports, 2);
      expect(seen.any((request) => request.name == 'Pierre 3'), isFalse);
    });

    test(
      'signalée par trois personnes, seuls ses soutiens la voient',
      () async {
        final asked = await appOf('ana').support('Lazulite');
        for (final uid in ['bob', 'cleo', 'dan']) {
          await appOf(uid).report(asked);
          await appOf(uid).report(asked);
          expect(await appOf(uid).getRequests(), isEmpty);
        }
        expect(await appOf('eve').getRequests(), isEmpty);
        expect((await only(appOf('ana'))).hidden, isTrue);
        for (final denies in [false, true]) {
          firestore.deniesHidden = denies;
          await expectLater(
            appOf('eve').support('Lazulite'),
            throwsA(isA<GoneException>()),
          );
        }
        firestore.deniesHidden = false;
        // Elle reste, vide et masquée : personne ne la republie.
        await appOf('ana').withdraw(asked);
        final left = await firestore.doc('requests/lazulite').get();
        expect((left['supports'], left['hidden']), (0, true));
      },
    );

    test('demandée par quelqu\'un d\'autre au même moment', () async {
      firestore.overtakers.add(() => appOf('bob').support('Lazulite'));
      expect((await appOf('ana').support('Lazulite')).supports, 2);
      expect((await only(appOf('eve'))).supports, 2);
    });

    test('effacée à la main, elle se retire encore', () async {
      await appOf('ana').support('Œil-de-faucon');
      await firestore.doc('requests/oeil-de-faucon').delete();
      final mine = (await appOf('ana').getMine()).single;
      expect((mine.id, mine.name), ('oeil-de-faucon', 'Oeil de faucon'));
      await appOf('ana').withdraw(mine);
      expect(await appOf('ana').getMine(), isEmpty);
    });
  });

  group('l\'écran', () {
    late FlakyRequests requests;
    setUp(() {
      requests = FlakyRequests(makers['communauté d\'exemple']!(''));
      setupLocator(
        stoneRepository: StoneRepository(bundle: FakeBundle(sampleCatalog)),
        requestRepository: requests,
      );
    });
    tearDown(() => locator.reset());

    List<String> names(RequestsModel model) => [
      for (final request in model.requests) request.name,
    ];

    test('les plus soutenues en tête, sans celles déjà au catalogue', () async {
      final model = RequestsModel();
      await model.load();
      expect(names(model), ['Lazulite', 'Œil-de-faucon', 'Scapolite']);
      expect(model.stoneNamed('RUBIS')?.id, 'ruby');
    });

    test(
      'entrée au catalogue, je vois encore celle que j\'ai demandée',
      () async {
        await requests.support('Rubis');
        final model = RequestsModel();
        await model.load();
        expect(names(model).first, 'Rubis');
      },
    );

    test('en panne, un soutien revient comme avant', () async {
      final model = RequestsModel();
      await model.load();
      requests.working = false;
      expect(await model.toggle(model.requests.first), RequestOutcome.failed);
      expect(
        (model.requests.first.supported, model.requests.first.supports),
        (false, 9),
      );
      expect(await model.ask('Autre'), RequestOutcome.failed);
      expect(names(model), hasLength(3));
      requests.error = const GoneException();
      expect(await model.toggle(model.requests.first), RequestOutcome.hidden);
      expect(names(model), ['Œil-de-faucon', 'Scapolite']);
    });

    test('retirer le dernier soutien l\'enlève', () async {
      final model = RequestsModel();
      await model.load();
      await model.ask('Séraphinite');
      expect(names(model).first, 'Séraphinite');
      await model.toggle(model.requests.first);
      expect(names(model), isNot(contains('Séraphinite')));
    });
  });
}
