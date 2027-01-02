import 'dart:io';
import 'dart:ui' show ImageDescriptor, ImmutableBuffer;

import 'package:edelsten/core/countries.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/name_search.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/country_names.dart';

/// Latin et ponctuation courante. Un autre caractère (indice, grec…) ferait
/// télécharger une police sur Internet par la version web.
final _printable = RegExp(r'^[\u0020-\u017F‘’“”–—…]+$');

/// Les licences de photo qu'on peut redistribuer avec un simple crédit.
final _freeLicense = RegExp(
  r'^(CC0|Domaine public|CC[ -]BY(-SA)?[ -]\d\.\d( \w\w)?)$',
);

/// Contrôle le vrai fichier livré : à faire passer après chaque ajout.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Stone> stones;
  setUpAll(() async => stones = await StoneRepository().getAllStones());

  test('au moins 270 pierres, distinctes et dans l’ordre alphabétique', () {
    expect(stones.length, greaterThanOrEqualTo(270));
    expect(stones.map((s) => s.id).toSet(), hasLength(stones.length));
    final names = [for (final stone in stones) searchKey(stone.title)];
    expect(names.toSet(), hasLength(stones.length));
    expect(names, [...names]..sort());
  });

  test('chaque pierre a sa date d’entrée, jamais à venir', () {
    // Un jour de marge : l'heure locale peut devancer UTC.
    final tomorrow = DateTime.now().toUtc().add(const Duration(days: 1));
    for (final stone in stones) {
      expect(stone.added, isNotNull, reason: stone.id);
      expect(stone.added!.isBefore(tomorrow), isTrue, reason: stone.id);
    }
  });

  test('chaque fiche est complète', () {
    for (final stone in stones) {
      expect(stone.id, matches(RegExp(r'^[a-z0-9-]+$')));
      final texts = {
        'title': stone.title,
        'overview': stone.overview,
        'ethymology': stone.ethymology,
        'description': stone.description,
        'hardness': stone.hardness,
        'group': stone.group,
        'cristallineSystem': stone.cristallineSystem,
        'chemicalComposition': stone.chemicalComposition,
        'countries': stone.countries.join(),
        for (final history in stone.histories) ...{
          'histoire ${history.title}': history.description,
          'titre de ${history.title}': history.title,
          'époque de ${history.title}': history.period,
        },
      };
      texts.forEach((field, text) {
        expect(text.trim(), isNotEmpty, reason: '${stone.id} : $field');
        expect(text, matches(_printable), reason: '${stone.id} : $field');
      });
      expect(stone.histories, isNotEmpty, reason: '${stone.id} : histories');
      expect(stone.colors, isNotEmpty, reason: '${stone.id} : colors');
      expect(stone.colors.toSet(), hasLength(stone.colors.length));
      final hardness = stone.hardnessRange;
      expect(hardness, isNotNull, reason: '${stone.id} : hardness');
      expect(hardness!.min, inInclusiveRange(1, hardness.max));
      expect(hardness.max, lessThanOrEqualTo(10), reason: stone.id);
    }
  });

  test('chaque provenance est un pays, ou une région rangée sous le sien', () {
    // Une région nouvelle s'ajoute à `countryOfRegion` ; sinon, elle ferait un
    // choix à part dans le filtre, et son pays ne la trouverait pas.
    for (final stone in stones) {
      expect(stone.countries.toSet(), hasLength(stone.countries.length));
      for (final country in stone.wholeCountries) {
        expect(countryNames, contains(country), reason: stone.id);
      }
    }
    expect(countryNames, containsAll(countryOfRegion.values.toSet()));
    expect(countryNames.intersection(countryOfRegion.keys.toSet()), isEmpty);
  });

  test('chaque donnée a sa source', () {
    for (final stone in stones) {
      for (final field in Stone.sourcedFields) {
        expect(
          stone.marksFor(field),
          isNotEmpty,
          reason: '${stone.id} : $field',
        );
      }
      for (final history in stone.histories) {
        expect(
          stone.marksForHistory(history),
          isNotEmpty,
          reason: '${stone.id} : ${history.title}',
        );
      }
      for (final source in stone.sources) {
        expect(source.title, matches(_printable), reason: stone.id);
        final url = Uri.parse(source.url);
        expect(url.scheme, 'https', reason: stone.id);
        // La version de la page qui a été lue, pas celle du jour.
        expect(url.queryParameters, contains('oldid'), reason: source.url);
        expect([
          ...Stone.sourcedFields,
          Stone.otherNamesField,
        ], containsAll(source.fields));
      }
    }
  });

  test('les autres noms ont leur source, et aucun n’est celui d’une fiche', () {
    // Que la page l'écrive vraiment se vérifie avec `tool/noms.mjs`.
    final titles = {for (final stone in stones) searchKey(stone.title)};
    for (final stone in stones) {
      expect(
        stone.marksFor(Stone.otherNamesField).isNotEmpty,
        stone.otherNames.isNotEmpty,
        reason: stone.id,
      );
      final names = stone.otherNames.map(searchKey).toSet();
      expect(names, hasLength(stone.otherNames.length), reason: stone.id);
      expect(names.intersection(titles), isEmpty, reason: stone.id);
      for (final name in stone.otherNames) {
        expect(name, matches(_printable), reason: stone.id);
        expect(
          searchByName(stones, name).stones,
          contains(stone),
          reason: name,
        );
      }
    }
  });

  test('des noms courants mènent à la bonne pierre', () {
    const typed = {
      'pierre à savon': 'soapstone',
      'rose inca': 'rhodochrosite',
      'carnéole': 'carnelian',
      'quartz aventurine': 'aventurine',
      'quartz violet': 'amethyst',
      'tourmaline rouge': 'rubellite',
      'tourmaline rose': 'rubellite',
      'tourmaline verte': 'verdelite',
      'tourmaline bleue': 'indicolite',
    };
    typed.forEach((name, id) {
      final found = searchByName(stones, name);
      expect(found.approximate, isFalse, reason: name);
      expect(found.stones.first.id, id, reason: name);
    });
  });

  test('des fautes courantes mènent à la bonne pierre', () {
    const typed = {
      'amethiste': 'amethyst',
      'ametyste': 'amethyst',
      'turcoise': 'turquoise',
      'labradorithe': 'labradorite',
      'quarz rose': 'rose-quartz',
      'aigue marrine': 'aquamarine',
      'crisocole': 'chrysocolla',
      'emmeraude': 'emerald',
      'obsidiene': 'obsidian',
      'lapis lazulis': 'lapis-lazuli',
      'oeil de tigres': 'tiger-eye',
      'topase': 'topaz',
      'cornalline': 'carnelian',
      'piritte': 'pyrite',
      'schorl': 'schorl',
      'cristal de roche': 'quartz',
      'fluorine': 'fluorite',
      'cianite': 'kyanite',
    };
    typed.forEach((name, id) {
      final found = suggestByName(stones, name);
      expect(found.map((stone) => stone.id), contains(id), reason: name);
      // « piritte » : la pyrite et celles dont un autre nom la dit.
      expect(found.length, lessThanOrEqualTo(4), reason: name);
    });
  });

  test('chaque photo est livrée, libre et créditée', () {
    final used = <String>{};
    for (final stone in stones) {
      expect(stone.pictures, isNotEmpty, reason: stone.id);
      for (final picture in stone.pictures) {
        used.add(picture.file);
        expect(File(picture.file).existsSync(), isTrue, reason: picture.file);
        expect(picture.author, isNotEmpty, reason: stone.id);
        expect(picture.license, matches(_freeLicense), reason: stone.id);
        expect(picture.url, startsWith('https://'), reason: stone.id);
      }
    }
    final shipped = Directory('assets/images/stones')
        .listSync()
        .map((file) => file.path);
    expect(shipped.toSet(), used);
  });

  test('deux pierres ne montrent pas la même photo', () {
    final pictures = stones.expand((stone) => stone.pictures).toList();
    final pages = pictures.map((picture) => picture.url);
    expect(pages.toSet(), hasLength(pictures.length));
  });

  test('chaque photo a une vignette légère, et aucune ne traîne', () {
    final used = <String>{};
    var total = 0;
    for (final picture in stones.expand((stone) => stone.pictures)) {
      final thumbnail = File(picture.thumbnail);
      expect(picture.thumbnail, isNot(picture.file));
      expect(
        thumbnail.existsSync(),
        isTrue,
        reason: '${picture.thumbnail} : lancer sh tool/vignettes.sh',
      );
      used.add(picture.thumbnail);
      final size = thumbnail.lengthSync();
      expect(size, lessThan(80 * 1000), reason: picture.thumbnail);
      total += size;
    }
    // Ce que coûte la liste entière à qui la fait défiler sur le web.
    expect(total / used.length, lessThan(35 * 1000));
    final shipped = Directory('assets/images/thumbnails')
        .listSync()
        .map((file) => file.path);
    expect(shipped.toSet(), used);
  });

  test('chaque photo a une miniature carrée, nette sur un téléphone, et '
      'aucune ne traîne', () async {
    final used = <String>{};
    var total = 0;
    for (final picture in stones.expand((stone) => stone.pictures)) {
      final reason = '${picture.miniature} : lancer sh tool/vignettes.sh';
      expect(picture.miniature, isNot(picture.file));
      final miniature = File(picture.miniature);
      expect(miniature.existsSync(), isTrue, reason: reason);
      used.add(picture.miniature);
      final bytes = miniature.readAsBytesSync();
      final image = await ImageDescriptor.encoded(
        await ImmutableBuffer.fromUint8List(bytes),
      );
      // 64 points, 3 pixels par point.
      expect((image.width, image.height), (192, 192), reason: reason);
      total += bytes.length;
    }
    // Gardées d'avance sur l'appareil : toutes comptent (docs/publier.md).
    expect(total / used.length, lessThan(5 * 1000));
    final shipped = Directory('assets/images/miniatures')
        .listSync()
        .map((file) => file.path);
    expect(shipped.toSet(), used);
  });

  test('une photo qui n’est pas livrée est sa propre vignette', () {
    const url = 'https://exemple.test/ruby.jpg';
    expect(const StonePicture(file: url).thumbnail, url);
    expect(const StonePicture(file: url).miniature, url);
    expect(const Stone(id: 'ruby', title: 'Rubis').thumbnail, isEmpty);
    expect(const Stone(id: 'ruby', title: 'Rubis').miniature, isEmpty);
  });
}
