import 'package:material_ui/material_ui.dart';

/// Un titre : un lecteur d'écran saute de l'un à l'autre.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.style = section, this.textAlign});

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  /// Le titre d'une page.
  static const TextStyle page = TextStyle(color: Colors.white, fontSize: 20);

  /// Le titre d'une partie de page.
  static const TextStyle section = TextStyle(
    color: Colors.white,
    fontWeight: FontWeight.bold,
  );

  /// Le même, sur une page claire.
  static const TextStyle light = TextStyle(fontWeight: FontWeight.bold);

  @override
  Widget build(BuildContext context) => Semantics(
    // Sans lui, le titre et le texte qui suit se diraient d'un bloc.
    container: true,
    header: true,
    child: Text(text, textAlign: textAlign, style: style),
  );
}
