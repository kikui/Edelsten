import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// L'aperçu montré quand on partage l'adresse d'Edelsten : une messagerie lit
/// les balises de `web/index.html` sans lancer l'appli.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final page = File('web/index.html').readAsStringSync();

  /// Le contenu d'une balise `<meta>`, qui doit y être une seule fois.
  String meta(String name) => RegExp(
    '<meta (?:name|property)="${RegExp.escape(name)}" content="([^"]*)">',
  ).allMatches(page).single.group(1)!;

  test('le nom et une phrase, assez courts pour ne pas être coupés', () {
    expect(meta('og:title'), startsWith('Edelsten'));
    expect(meta('og:title').length, lessThanOrEqualTo(60));
    expect(meta('og:site_name'), 'Edelsten');
    expect(meta('og:description').length, inInclusiveRange(50, 125));
  });

  test('la même phrase pour les moteurs de recherche et l\'installation', () {
    final manifest =
        jsonDecode(File('web/manifest.json').readAsStringSync()) as Map;
    expect(meta('description'), meta('og:description'));
    expect(manifest['description'], meta('og:description'));
  });

  test('une image à l\'adresse complète, donnée à la compilation', () async {
    const address = '{{SITE_ADDRESS}}';
    expect(meta('og:image'), startsWith(address));
    expect(meta('twitter:card'), 'summary_large_image');

    final file = File('web/${meta('og:image').substring(address.length)}');
    final bytes = file.readAsBytesSync();
    expect(meta('og:image:type'), 'image/jpeg');
    expect(bytes.take(3), [0xFF, 0xD8, 0xFF], reason: 'un vrai JPEG');
    // Au-delà d'environ 300 Ko, WhatsApp peut ne pas la montrer.
    expect(bytes.length, lessThan(300 * 1000));
    final image = (await (await ui.instantiateImageCodec(
      bytes,
    )).getNextFrame()).image;
    expect('${image.width}', meta('og:image:width'));
    expect('${image.height}', meta('og:image:height'));
    expect(meta('og:image:alt'), isNotEmpty);
  });

  test('pas d\'og:url, qui ferait perdre la pierre d\'un lien partagé', () {
    expect(page, isNot(contains('property="og:url"')));
  });

  test('l\'image ne montre que des photos libres sans crédit à donner', () {
    final licenses = {
      for (final stone in jsonDecode(
        File('assets/data/stones.json').readAsStringSync(),
      ) as List)
        for (final picture in (stone as Map)['pictures'] as List)
          (picture as Map)['file']: picture['license'],
    };
    final photos = RegExp(r'\.\./(assets/images/stones/[^"]+)')
        .allMatches(File('tool/apercu.html').readAsStringSync())
        .map((match) => match.group(1))
        .toList();
    expect(photos, isNotEmpty);
    for (final photo in photos) {
      expect(licenses[photo], anyOf('CC0', 'Domaine public'), reason: photo);
    }
  });
}
