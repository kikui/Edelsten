import 'package:material_ui/material_ui.dart';

/// Demande avant de perdre un texte. Fermer la question vaut [keep].
Future<bool> confirmLoss(
  BuildContext context, {
  required String title,
  required String content,
  required String action,
  String keep = 'Garder',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(content),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(keep),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
