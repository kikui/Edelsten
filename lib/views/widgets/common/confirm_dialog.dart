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
      // Téléphone couché, le clavier met un instant à se fermer.
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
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
