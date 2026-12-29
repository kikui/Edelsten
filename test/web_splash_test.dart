import 'dart:io';

import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// L'écran d'ouverture de la version web est écrit à la main dans
/// `web/index.html`, hors de Flutter : ces tests le gardent d'accord avec
/// l'appli.
void main() {
  final page = File('web/index.html').readAsStringSync();
  final splash = page.indexOf('id="splash"');

  String css(Color color) =>
      '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

  test('le nom et le logo sont dans la page, avant le code de l\'appli', () {
    final name = page.indexOf('>Edelsten</div>');
    expect(splash, isNonNegative);
    expect(name, greaterThan(splash));
    expect(page.indexOf('flutter_bootstrap.js" async'), greaterThan(name));
  });

  test('le logo est un fichier livré avec l\'appli', () {
    // Flutter range les ressources dans `assets/`, avec leur chemin complet.
    final logo = RegExp(r'<img src="assets/([^"]+)"').firstMatch(page);
    expect(logo, isNotNull);
    expect(File(logo!.group(1)!).existsSync(), isTrue);
  });

  test('l\'écran part à la première image, et une panne se voit', () {
    expect(page, contains("addEventListener('flutter-first-frame'"));
    expect(page, contains("addEventListener('error', fail, true)"));
    expect(page, contains("addEventListener('unhandledrejection', fail)"));
  });

  testWidgets('les couleurs sont celles de l\'appli', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: GradientBackground(child: LogoWidget())),
    );
    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(GradientBackground),
        matching: find.byType(DecoratedBox),
      ),
    );
    final gradient = (box.decoration as BoxDecoration).gradient!;
    expect(
      page,
      contains(
        'linear-gradient(to bottom left, ${gradient.colors.map(css).join(', ')})',
      ),
    );
    final name = tester.widget<Text>(find.text('Edelsten'));
    expect(page, contains('color: ${css(name.style!.color!)};'));
  });
}
