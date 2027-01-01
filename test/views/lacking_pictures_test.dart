import 'dart:convert';

import 'package:edelsten/core/services/lacking_pictures.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/views/widgets/stones/stone_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Des images d'un point, et le nombre de fois où chacune est demandée.
class PictureBundle extends CachingAssetBundle {
  final Set<String> unreachable = {};
  final List<String> asked = [];

  @override
  Future<ByteData> load(String key) async {
    if (key.startsWith('AssetManifest')) {
      return const StandardMessageCodec().encodeMessage(<String, Object>{})!;
    }
    asked.add(key);
    if (unreachable.contains(key)) throw FlutterError('injoignable : $key');
    return ByteData.sublistView(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
        'WjR9awAAAABJRU5ErkJggg==',
      ),
    );
  }
}

void main() {
  const ruby = 'assets/images/thumbnails/ruby.webp';
  const opal = 'assets/images/thumbnails/opal.webp';
  late NetworkStatus network;
  late LackingPictures pictures;
  late PictureBundle bundle;

  void start({List<Duration> delays = const []}) {
    network = NetworkStatus();
    pictures = LackingPictures(network, delays: delays);
    bundle = PictureBundle();
    setupLocator(networkStatus: network, lackingPictures: pictures);
  }

  setUp(start);
  tearDown(() {
    pictures.dispose();
    return locator.reset();
  });

  Future<void> settle(WidgetTester tester) async {
    // Le décodage d'une image se fait hors du temps simulé.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  Future<void> show(WidgetTester tester, List<String> sources) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DefaultAssetBundle(
          bundle: bundle,
          child: Column(
            children: [
              for (final source in sources)
                StoneImage(source, missing: const Text('manque')),
            ],
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Finder shown() => find.byWidgetPredicate(
    (widget) => widget is RawImage && widget.image != null,
  );

  testWidgets('une image remplacée est redemandée au retour du réseau, sans '
      'disparaître entre-temps ; les autres non', (tester) async {
    network.value = true;
    await show(tester, [ruby, opal]);
    pictures.add(ruby);
    expect(shown(), findsNWidgets(2));
    expect(bundle.asked, [ruby, opal]);

    network.value = false;
    await tester.pump();
    expect(shown(), findsNWidgets(2));
    await settle(tester);
    expect(bundle.asked, [ruby, opal, ruby]);
    expect(shown(), findsNWidgets(2));

    network.value = true;
    network.value = false;
    await settle(tester);
    expect(bundle.asked, hasLength(3), reason: 'plus rien ne manque');
  });

  testWidgets('une image injoignable revient avec le réseau', (tester) async {
    network.value = true;
    bundle.unreachable.add(ruby);
    await show(tester, [ruby]);
    expect(find.text('manque'), findsOneWidget);

    // Toujours pas : le signal suivant la redemande encore.
    network.value = false;
    await settle(tester);
    expect(find.text('manque'), findsOneWidget);
    bundle.unreachable.clear();
    pictures.retry();
    await settle(tester);
    expect(find.text('manque'), findsNothing);
    expect(shown(), findsOneWidget);
    expect(bundle.asked, [ruby, ruby, ruby]);
  });

  testWidgets('une image qui n\'était plus à l\'écran est redemandée quand on '
      'y revient', (tester) async {
    await show(tester, [ruby]);
    pictures.add(ruby);
    await show(tester, [opal]);
    pictures.retry();
    await settle(tester);
    expect(bundle.asked, [ruby, opal]);
    await show(tester, [ruby]);
    expect(bundle.asked, [ruby, opal, ruby]);
  });

  testWidgets('une autre pierre ne montre pas l\'image d\'avant', (
    tester,
  ) async {
    bundle.unreachable.add(opal);
    await show(tester, [ruby]);
    await show(tester, [opal]);
    expect(shown(), findsNothing);
    expect(find.text('manque'), findsOneWidget);
  });

  testWidgets('sans signe du réseau, quelques essais de plus en plus espacés', (
    tester,
  ) async {
    await locator.reset();
    pictures.dispose();
    start(delays: const [Duration(seconds: 10), Duration(seconds: 30)]);
    var retries = 0;
    // Ce qui manque manque encore à chaque essai.
    pictures.addListener(() {
      retries++;
      pictures.add(ruby);
    });
    pictures.add(ruby);
    pictures.add(opal);
    await tester.pump(const Duration(seconds: 9));
    expect(retries, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(retries, 1);
    await tester.pump(const Duration(seconds: 30));
    expect(retries, 2);
    await tester.pump(const Duration(hours: 1));
    expect(retries, 2);

    // Hors connexion, rien à essayer ; au retour, tout recommence.
    network.value = true;
    await tester.pump(const Duration(hours: 1));
    expect(retries, 2);
    network.value = false;
    expect(retries, 3);
    await tester.pump(const Duration(seconds: 10));
    expect(retries, 4);
    network.value = true;
  });

  test('l\'adresse publiée d\'une image mène à sa source', () {
    const site = 'https://pierres.example/assets/assets/images';
    expect(
      sourceOfUrl('$site/thumbnails/fire-agate.0a1b2c3d.webp'),
      'assets/images/thumbnails/fire-agate.webp',
    );
    expect(
      sourceOfUrl('$site/stones/ruby.jpg'),
      'assets/images/stones/ruby.jpg',
    );
    expect(sourceOfUrl('https://pierres.example/logo.png'), isNull);
  });
}
