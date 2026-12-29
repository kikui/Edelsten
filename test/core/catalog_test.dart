import 'dart:io';

import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Latin et ponctuation courante. Un autre caractère (indice, grec…) ferait
/// télécharger une police sur Internet par la version web.
final _printable = RegExp(r'^[\u0020-\u017F‘’“”–—…]+$');

/// Contrôle le vrai fichier livré : à faire passer après chaque ajout.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('le catalogue livré est complet et cohérent', () async {
    final stones = await StoneRepository().getAllStones();
    expect(stones, isNotEmpty);
    expect(stones.map((s) => s.id).toSet(), hasLength(stones.length));
    expect(stones.map((s) => s.title).toSet(), hasLength(stones.length));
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
        for (final history in stone.histories)
          'histoire ${history.title}': history.description,
      };
      texts.forEach((field, text) {
        expect(text.trim(), isNotEmpty, reason: '${stone.id} : $field');
        expect(text, matches(_printable), reason: '${stone.id} : $field');
      });
      expect(stone.colors, isNotEmpty, reason: '${stone.id} : colors');
      expect(stone.colors.toSet(), hasLength(stone.colors.length));
      final hardness = stone.hardnessRange;
      expect(hardness, isNotNull, reason: '${stone.id} : hardness');
      expect(hardness!.min, inInclusiveRange(1, hardness.max));
      expect(hardness.max, lessThanOrEqualTo(10), reason: stone.id);
      for (final picture in [stone.defaultPicture, ...stone.pictures]) {
        if (picture.isEmpty) continue;
        expect(picture, startsWith('assets/'), reason: stone.id);
        expect(File(picture).existsSync(), isTrue, reason: picture);
      }
    }
  });
}
