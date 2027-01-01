import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/services/daily_quota.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:edelsten/firebase_setup.dart';
import 'package:edelsten/views/widgets/common/quota_text.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/fake_firestore.dart';

void main() {
  test('la remise à zéro : minuit à Los Angeles, été comme hiver', () {
    for (final (now, reset) in [
      ('2026-12-30T20:00Z', '2026-12-31T08:00Z'),
      ('2026-12-31T07:59Z', '2026-12-31T08:00Z'),
      ('2026-12-31T08:00Z', '2027-01-01T08:00Z'),
      ('2026-07-10T03:00Z', '2026-07-10T07:00Z'),
      ('2026-07-31T12:00Z', '2026-08-01T07:00Z'),
      // L'heure d'été y commence le 14 mars 2027, à 2 h, donc après minuit.
      ('2027-03-13T20:00Z', '2027-03-14T08:00Z'),
      ('2027-03-14T20:00Z', '2027-03-15T07:00Z'),
      // Et finit le 7 novembre 2027.
      ('2027-11-06T20:00Z', '2027-11-07T07:00Z'),
      ('2027-11-07T20:00Z', '2027-11-08T08:00Z'),
      // Un 1er novembre qui est un dimanche.
      ('2026-10-31T20:00Z', '2026-11-01T07:00Z'),
      ('2026-11-01T20:00Z', '2026-11-02T08:00Z'),
    ]) {
      expect(
        DailyQuota.nextReset(DateTime.parse(now)),
        DateTime.parse(reset),
        reason: now,
      );
    }
  });

  test('le moment se dit avec sa date, à l\'heure de l\'appareil', () {
    expect(
      momentText(DateTime(2026, 12, 31, 9), link: 'vers'),
      'jeudi 31 décembre vers 9 h',
    );
    expect(
      momentText(DateTime(2027, 8, 1, 13, 5), link: 'après'),
      'dimanche 1er août après 13 h 05',
    );
  });

  group('une demande', () {
    late DailyQuota quota;
    late NetworkStatus network;
    late OnlineConnection online;
    late bool exhausted;
    late int probes;

    setUp(() {
      quota = DailyQuota(now: () => DateTime.utc(2026, 12, 30, 20));
      network = NetworkStatus();
      exhausted = false;
      probes = 0;
      final firestore = MemoryFirestore();
      online = OnlineConnection(
        () async => (firestore: firestore, auth: MockFirebaseAuth()),
        network: network,
        quota: quota,
        readsExhausted: () async {
          probes++;
          return exhausted;
        },
      );
    });

    FirebaseException refusal(String code) =>
        FirebaseException(plugin: 'cloud_firestore', code: code);

    Future<void> fails(Object error) => expectLater(
      online.ask<void>((_, _) async => throw error),
      throwsA(same(error)),
    );

    test('refusée faute d\'offre : on sait quand revenir', () async {
      await fails(refusal('resource-exhausted'));
      expect(quota.backAt, DateTime.utc(2026, 12, 31, 8));
      expect(probes, 0);
    });

    test('« injoignable » : vérifié avant d\'accuser le réseau', () async {
      await fails(refusal('unavailable'));
      expect(quota.backAt, isNull);
      exhausted = true;
      await fails(refusal('unavailable'));
      expect(quota.backAt, isNotNull);
      quota.clear();
      // Dans une transaction, sur le web, l'erreur perd son type.
      await fails('erreur sans nom');
      expect(quota.backAt, isNotNull);
      expect(probes, 3);
    });

    test('épuisée : redemander ne passe plus par le SDK', () async {
      exhausted = true;
      quota.exhaust();
      var asked = 0;
      Future<int> ask() => online.ask((_, _) async => ++asked);
      await expectLater(ask(), throwsA(isA<QuotaException>()));
      expect(asked, 0);
      expect(quota.backAt, isNotNull);

      exhausted = false;
      expect(await ask(), 1);
      expect(quota.backAt, isNull);
      await ask();
      expect(probes, 2, reason: 'rien à vérifier quand tout va bien');
    });

    test('un autre échec n\'est jamais pris pour l\'offre épuisée', () async {
      exhausted = true;
      await fails(refusal('permission-denied'));
      await fails(const GoneException());
      network.value = true;
      await expectLater(
        online.ask((_, _) async => 1),
        throwsA(isA<OfflineException>()),
      );
      expect(quota.backAt, isNull);
      expect(probes, 0);
    });
  });

  test(
    'vérifier l\'offre : une lecture des tendances, 429 si épuisée',
    () async {
      Uri? asked;
      Future<bool> answer(int status) => readsExhausted(
        {'FIREBASE_PROJECT_ID': 'demo-essai', 'FIREBASE_API_KEY': 'inventee'},
        client: MockClient((request) async {
          asked = request.url;
          return http.Response('{}', status);
        }),
      );
      expect(await answer(429), isTrue);
      expect(
        '$asked',
        'https://firestore.googleapis.com/v1/projects/demo-essai/databases/'
            '(default)/documents/trends/all?key=inventee',
      );
      expect(await answer(200), isFalse);
      expect(await answer(503), isFalse);
      expect(
        await readsExhausted(
          const {},
          client: MockClient((_) => throw http.ClientException('coupé')),
        ),
        isFalse,
      );
    },
  );

  group('un document public, lu sans le SDK', () {
    Future<Map<String, dynamic>?> answer(int status, [String body = '{}']) =>
        readDirectly(
          {'FIREBASE_PROJECT_ID': 'demo-essai', 'FIREBASE_API_KEY': 'inventee'},
          'trends/all',
          client: MockClient((request) async {
            expect(
              '${request.url}',
              'https://firestore.googleapis.com/v1/projects/demo-essai/'
                  'databases/(default)/documents/trends/all?key=inventee',
            );
            return http.Response(body, status);
          }),
        );

    test('ses valeurs perdent leur type Firestore', () async {
      const body = '''
{"name": "projects/demo-essai/databases/(default)/documents/trends/all",
 "fields": {
  "stone": {"stringValue": "ruby"},
  "shown": {"booleanValue": true},
  "nothing": {"nullValue": null},
  "list": {"arrayValue": {"values": [{"integerValue": "1"}]}},
  "empty": {"arrayValue": {}},
  "stones": {"mapValue": {"fields": {"ruby": {"mapValue": {"fields": {
    "people": {"integerValue": "12"}, "words": {"mapValue": {}}}}}}}}}}''';
      expect(await answer(200, body), {
        'stone': 'ruby',
        'shown': true,
        'nothing': null,
        'list': [1],
        'empty': isEmpty,
        'stones': {
          'ruby': {'people': 12, 'words': isEmpty},
        },
      });
    });

    test('absent, refusé faute d\'offre, ou en panne', () async {
      expect(await answer(404), isNull);
      await expectLater(answer(429), throwsA(isA<QuotaException>()));
      await expectLater(answer(503), throwsA(isA<http.ClientException>()));
    });
  });

  group('lire un document : sans le SDK d\'abord', () {
    late DailyQuota quota;
    late NetworkStatus network;
    late OnlineConnection online;
    late Future<Map<String, dynamic>?> Function() direct;
    late int connections;

    setUp(() async {
      quota = DailyQuota(now: () => DateTime.utc(2026, 12, 30, 20));
      network = NetworkStatus();
      connections = 0;
      final firestore = MemoryFirestore();
      await firestore.doc('trends/all').set({'par': 'le SDK'});
      online = OnlineConnection(
        () async {
          connections++;
          return (firestore: firestore, auth: MockFirebaseAuth());
        },
        network: network,
        quota: quota,
        readDirectly: (_) => direct(),
      );
    });

    test('il se prépare derrière, sans qu\'on l\'attende', () async {
      direct = () async => {'par': 'une demande'};
      quota.exhaust();
      expect(await online.read('trends/all'), {'par': 'une demande'});
      expect(quota.backAt, isNull);
      expect(connections, 1);
    });

    test('en panne : par le SDK', () async {
      direct = () async => throw http.ClientException('coupé');
      expect(await online.read('trends/all'), {'par': 'le SDK'});
    });

    test('offre épuisée : on sait quand revenir, sans le SDK', () async {
      direct = () async => throw const QuotaException();
      await expectLater(
        online.read('trends/all'),
        throwsA(isA<QuotaException>()),
      );
      expect(quota.backAt, DateTime.utc(2026, 12, 31, 8));
      expect(connections, 0);
    });

    test('hors connexion : rien n\'est demandé', () async {
      direct = () => fail('demandé sans réseau');
      network.value = true;
      await expectLater(
        online.read('trends/all'),
        throwsA(isA<OfflineException>()),
      );
      expect(connections, 0);
    });
  });
}
