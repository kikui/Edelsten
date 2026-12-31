import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/main.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_data.dart';

/// Avec le vrai catalogue : ce que chaque écran demande comme photos, donc ce
/// que la version web télécharge.
void main() {
  setUp(() {
    useMemoryStore();
    setupLocator(
      correctionRepository: SampleCorrectionRepository(
        bundle: FakeBundle('[]'),
      ),
    );
  });
  tearDown(() => locator.reset());

  List<String> photos(WidgetTester tester) => [
    for (final image in tester.widgetList<StoneImage>(
      find.byType(StoneImage, skipOffstage: false),
    ))
      image.source,
  ];

  final isThumbnail = startsWith('assets/images/thumbnails/');

  testWidgets('des miniatures sur l’accueil, des vignettes dans la liste, et '
      'seulement près de l’écran ; la fiche montre la photo entière', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(photos(tester), isNotEmpty);
    expect(
      photos(tester),
      everyElement(startsWith('assets/images/miniatures/')),
    );

    await tester.tap(find.text('Ouvrir le grimoire'));
    await tester.pumpAndSettle();
    final list = find.byType(StonesListViewWidget);
    final listed = tester.widgetList<StoneImage>(
      find.descendant(
        of: list,
        matching: find.byType(StoneImage, skipOffstage: false),
      ),
    );
    expect(listed.map((image) => image.source), everyElement(isThumbnail));
    expect(listed.length, inInclusiveRange(3, 6));

    final first = find.byType(StoneListItem).first;
    final thumbnail = tester
        .widget<StoneImage>(
          find.descendant(of: first, matching: find.byType(StoneImage)),
        )
        .source;
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<StoneImage>(find.byType(StoneImage))
          .map((image) => image.source),
      contains(
        thumbnail
            .replaceFirst('/thumbnails/', '/stones/')
            .replaceFirst('.webp', '.jpg'),
      ),
    );
  });
}
