import 'package:material_ui/material_ui.dart';

class MessageText extends StatelessWidget {
  const MessageText(this.message, {super.key, this.header = false});

  final String message;

  /// Vrai si l'écran n'a pas d'autre titre.
  final bool header;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Semantics(
        header: header,
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 20),
        ),
      ),
    );
  }
}
