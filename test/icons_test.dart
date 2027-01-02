import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// Les icônes sortent de `tool/icones.mjs`, d'après `assets/images/logo.png`.
/// Ces tests vérifient que chaque plateforme y trouve ce qu'elle attend.
class Icon {
  Icon(this.path, this.width, this.height, this.rgba);

  final String path;
  final int width;
  final int height;
  final Uint8List rgba;

  static Future<Icon> read(String path) async {
    final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
    final image = (await codec.getNextFrame()).image;
    final data = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    return Icon(path, image.width, image.height, data!.buffer.asUint8List());
  }

  /// Le type de couleur écrit dans le PNG : 2 = sans canal de transparence.
  int get colorType => File(path).readAsBytesSync()[25];

  /// La part de l'image dans l'orange du logo.
  double get orange =>
      _count((r, g, b, a) => a > 200 && _near(r, g, b, 248, 171, 75)) /
      (width * height);

  /// La distance au centre, en part du côté, du point dessiné le plus éloigné :
  /// ni transparent, ni du blanc du fond.
  double get reach {
    var farthest = 0.0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final at = (y * width + x) * 4;
        if (rgba[at + 3] < 32) continue;
        if (_near(rgba[at], rgba[at + 1], rgba[at + 2], 255, 255, 255)) {
          continue;
        }
        farthest = max(
          farthest,
          sqrt(pow(x + 0.5 - width / 2, 2) + pow(y + 0.5 - height / 2, 2)),
        );
      }
    }
    return farthest / width;
  }

  int _count(bool Function(int r, int g, int b, int a) test) {
    var count = 0;
    for (var at = 0; at < rgba.length; at += 4) {
      if (test(rgba[at], rgba[at + 1], rgba[at + 2], rgba[at + 3])) count++;
    }
    return count;
  }

  static bool _near(int r, int g, int b, int red, int green, int blue) =>
      (r - red).abs() < 12 && (g - green).abs() < 12 && (b - blue).abs() < 12;
}

/// Une icône carrée de `size` px, qui montre bien le logo.
Future<Icon> logoIcon(String path, int size) async {
  final icon = await Icon.read(path);
  expect((icon.width, icon.height), (size, size), reason: path);
  expect(icon.orange, greaterThan(0.1), reason: '$path ne montre pas le logo');
  return icon;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'version web : le manifeste, l\'onglet et l\'écran d\'accueil',
    () async {
      final manifest =
          jsonDecode(File('web/manifest.json').readAsStringSync()) as Map;
      final icons = (manifest['icons'] as List).cast<Map>();
      expect(icons, hasLength(4));
      for (final entry in icons) {
        final size = int.parse((entry['sizes'] as String).split('x').first);
        final icon = await logoIcon('web/${entry['src']}', size);
        // Opaques : iOS remplit de noir la transparence d'apple-touch-icon.
        expect(icon.colorType, 2, reason: icon.path);
        if (entry['purpose'] == 'maskable') {
          // Le système découpe tout ce qui sort d'un cercle de rayon 40 %.
          expect(icon.reach, lessThanOrEqualTo(0.4), reason: icon.path);
        }
      }
      await logoIcon('web/favicon.png', 96);
    },
  );

  test('Android : une icône par densité, et l\'adaptative', () async {
    const res = 'android/app/src/main/res';
    const densities = {
      'mdpi': 1.0,
      'hdpi': 1.5,
      'xhdpi': 2.0,
      'xxhdpi': 3.0,
      'xxxhdpi': 4.0,
    };
    for (final MapEntry(key: density, value: factor) in densities.entries) {
      final folder = '$res/mipmap-$density';
      await logoIcon('$folder/ic_launcher.png', (48 * factor).round());
      final foreground = await logoIcon(
        '$folder/ic_launcher_foreground.png',
        (108 * factor).round(),
      );
      // Jamais découpé : un cercle de 66 dp sur 108.
      expect(foreground.reach, lessThanOrEqualTo(33 / 108));
      expect(foreground.rgba[3], 0, reason: 'le fond vient de la couleur');
    }
    final adaptive = File('$res/mipmap-anydpi-v26/ic_launcher.xml')
        .readAsStringSync();
    expect(adaptive, contains('@mipmap/ic_launcher_foreground'));
    expect(adaptive, contains('@color/ic_launcher_background'));
    expect(
      File('$res/values/ic_launcher_background.xml').readAsStringSync(),
      contains('name="ic_launcher_background"'),
    );
    final app = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(app, contains('android:icon="@mipmap/ic_launcher"'));
    expect(app, contains('android:label="Edelsten"'));
    // Dix images, lues quand les autres tests laissent la main.
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('iOS : chaque taille annoncée, sans transparence', () async {
    const folder = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    final contents =
        jsonDecode(File('$folder/Contents.json').readAsStringSync()) as Map;
    for (final image in (contents['images'] as List).cast<Map>()) {
      final points = double.parse((image['size'] as String).split('x').first);
      final scale = int.parse((image['scale'] as String).replaceAll('x', ''));
      final icon = await logoIcon(
        '$folder/${image['filename']}',
        (points * scale).round(),
      );
      // L'App Store refuse un canal de transparence.
      expect(icon.colorType, 2, reason: icon.path);
    }
    // Vingt images à lire : a dépassé 30 s sur une machine très occupée.
  }, timeout: const Timeout(Duration(minutes: 2)));
}
