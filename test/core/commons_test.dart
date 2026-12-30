import 'dart:convert';
import 'dart:io';

import 'package:edelsten/core/commons_file.dart';
import 'package:edelsten/core/services/commons_lookup.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final examples = jsonDecode(
    File('firebase/commons.examples.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  group('lien', () {
    test('pages et licences, comme dans les règles', () {
      final valid = RegExp('^${CommonsFile.pattern}\$');
      for (final url in examples['accepted'] as List) {
        expect(CommonsFile.parse(url as String)?.url, url);
      }
      for (final url in examples['refused'] as List) {
        expect(valid.hasMatch(url as String), isFalse, reason: url);
      }
      for (final license in examples['licenses'] as List) {
        expect(CommonsFile.licenseOf(license as String), license);
      }
      for (final license in examples['refusedLicenses'] as List) {
        expect(CommonsFile.licenseOf(license as String), isNull);
      }
      expect(CommonsFile.licenseOf('Public domain'), 'Domaine public');
    });

    test('toutes les façons de copier une photo', () {
      for (final link in [
        ' https://commons.wikimedia.org/wiki/File:Quartz,_Tibet.jpg ',
        'commons.wikimedia.org/wiki/File:Quartz, Tibet.jpg',
        'https://commons.m.wikimedia.org/wiki/File:Quartz,_Tibet.jpg?uselang=fr',
        'https://commons.wikimedia.org/wiki/Fichier:Quartz%2C_Tibet.jpg#Licence',
        'https://commons.wikimedia.org/wiki/Quartz#/media/File:Quartz,_Tibet.jpg',
        'https://fr.wikipedia.org/wiki/Quartz#/media/Fichier:Quartz,_Tibet.jpg',
        'https://fr.wikipedia.org/wiki/Fichier:Quartz,_Tibet.jpg',
        'https://upload.wikimedia.org/wikipedia/commons/1/14/Quartz%2C_Tibet.jpg',
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/14/Quartz%2C_Tibet.jpg/960px-Quartz%2C_Tibet.jpg?utm_source=x',
      ]) {
        expect(
          CommonsFile.parse(link)?.name,
          'Quartz,_Tibet.jpg',
          reason: link,
        );
      }
    });

    test('ni une autre page, ni un autre site, ni un lien cassé', () {
      for (final link in [
        '',
        'une photo de quartz',
        'https://[',
        'https://commons.wikimedia.org/wiki/Quartz',
        'https://commons.wikimedia.org/wiki/File:Quartz.svg',
        'https://commons.wikimedia.org/wiki/File:%FF.jpg',
        'https://commons.wikimedia.org/wiki/File:${'é' * 50}.jpg',
        'https://commons.wikimedia.org@example.org/wiki/File:Quartz.jpg',
        'https://example.org/wiki/File:Quartz.jpg',
        // Une image de Wikipédia seulement : souvent pas sous licence libre.
        'https://upload.wikimedia.org/wikipedia/en/1/14/Quartz.jpg',
      ]) {
        expect(CommonsFile.parse(link), isNull, reason: link);
      }
    });

    test('l\'image se déduit du nom, comme sur Commons', () {
      expect(
        CommonsFile.named('Quartz, Tibet.jpg')!.image,
        'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/14/'
        'Quartz%2C_Tibet.jpg/960px-Quartz%2C_Tibet.jpg',
      );
    });
  });

  group('auteur', () {
    test('le texte seul, sans adresses', () {
      for (final MapEntry(key: html, value: author) in {
        '<a href="//x" title="User:JJ">JJ Harrison</a> '
                '(<a href="https://j.example">https://www.jj.com.au/</a>)':
            'JJ Harrison',
        'Rob Lavinsky, <a href="x">iRocks.com</a> – www.irocks.com':
            'Rob Lavinsky, iRocks',
        'lune@example.org': 'lune',
        'Tom &amp; L&#039;&eacute;t&#xE9;': 'Tom & L\' té',
        '<div class="x">Ana</div><div>Bob</div>': 'Ana Bob',
        'Unknown author<span style="display: none;">Unknown author</span>':
            'Auteur non nommé',
        '<a href="https://x.example">https://x.example</a>': '',
      }.entries) {
        expect(plainAuthor(html), author, reason: html);
      }
      expect(plainAuthor('😀' * 300).runes, hasLength(200));
    });
  });

  group('réponse de Commons', () {
    /// Une réponse au format de l'API, vu le 30/12/2026.
    Map<String, dynamic> page({
      String license = 'CC BY-SA 2.5',
      String artist = '<a href="//x">JJ Harrison</a>',
      int width = 1592,
      String image = '1/14/Quartz%2C_Tibet.jpg/500px-Quartz%2C_Tibet.jpg',
    }) => {
      'title': 'File:Quartz, Tibet.jpg',
      'imageinfo': [
        {
          'width': width,
          'thumburl':
              'https://thumb.wikimedia.org/wikipedia/commons/thumb/$image'
              '?utm_source=x',
          'extmetadata': {
            'Artist': {'value': artist},
            'LicenseShortName': {'value': license},
          },
        },
      ],
    };

    late Uri asked;
    Future<CommonsPicture> look(Object? answer, {int status = 200}) =>
        lookUpOnCommons(
          CommonsFile.named('quartz, Tibet.jpg')!,
          client: MockClient((request) async {
            asked = request.url;
            return http.Response.bytes(utf8.encode(jsonEncode(answer)), status);
          }),
        );
    Future<CommonsPicture> lookPage(Map<String, dynamic> page) => look({
      'query': {
        'pages': [page],
      },
    });

    test('auteur, licence, et le vrai nom de la photo', () async {
      final found = await lookPage(page());
      expect(asked.host, 'commons.wikimedia.org');
      expect(asked.queryParameters['titles'], 'File:quartz,_Tibet.jpg');
      expect(asked.queryParameters['origin'], '*');
      expect(found, (
        file: CommonsFile.named('Quartz, Tibet.jpg'),
        author: 'JJ Harrison',
        license: 'CC BY-SA 2.5',
      ));
    });

    test('ce qui ne convient pas est dit', () async {
      for (final MapEntry(key: message, value: page) in {
        'n’existe pas': {'title': 'File:Quartz, Tibet.jpg', 'missing': true},
        'licence': page(license: 'GFDL'),
        'trop petite': page(width: 500),
        'ne peut pas être reprise': page(image: '1/14/autre.jpg'),
        'qui est son auteur': page(artist: ''),
        'nom de son auteur': page(artist: 'Connard'),
      }.entries) {
        await expectLater(
          lookPage(page),
          throwsA(
            isA<PictureProblem>().having(
              (problem) => problem.message,
              'message',
              contains(message),
            ),
          ),
        );
      }
    });

    test('une panne n\'accuse pas la photo', () async {
      for (final (answer, status) in [
        (
          {
            'error': {'code': 'busy'},
          },
          200,
        ),
        ({}, 503),
      ]) {
        await expectLater(
          look(answer, status: status),
          throwsA(isNot(isA<PictureProblem>())),
        );
      }
    });
  });
}
