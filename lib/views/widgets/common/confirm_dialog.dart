import 'package:material_ui/material_ui.dart';

/// Demande avant de perdre un texte. Fermer la question vaut « Garder ».
Future<bool> confirmLoss(
  BuildContext context, {
  required String title,
  required String content,
  required String action,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(content),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Garder'),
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
