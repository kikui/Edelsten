import 'package:edelsten/views/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('affiche le titre et le contenu', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TitleAndDescription(title: 'T', content: 'D'),
      ),
    );
    expect(find.text('T'), findsOneWidget);
    expect(find.text('D'), findsOneWidget);
  });
}
