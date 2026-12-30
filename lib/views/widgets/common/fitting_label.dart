import 'package:material_ui/material_ui.dart';

/// L'étiquette d'un champ ou d'un choix, d'une seule ligne : en grand texte, elle
/// rétrécit pour tenir au lieu de perdre sa fin.
class FittingLabel extends StatelessWidget {
  const FittingLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text));
}
