import 'package:edelsten/core/services/share_sheet.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Envoie une adresse ou un texte (l'un des deux) : par le partage du
/// téléphone, sinon en le copiant. [context] est celui du bouton touché.
/// [copied] le dit une fois copié ; [failed], quand rien n'a marché.
Future<void> shareOrCopy(
  BuildContext context, {
  Uri? address,
  String? text,
  required String copied,
  required String failed,
}) async {
  assert((address == null) != (text == null));
  final messenger = ScaffoldMessenger.of(context);
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  // Rien à attendre avant : un navigateur n'ouvre le partage que juste après
  // l'appui.
  try {
    if (await openShareSheet(address: address, text: text, origin: origin)) {
      return;
    }
  } catch (_) {}
  Widget message = Text(copied);
  try {
    await Clipboard.setData(ClipboardData(text: text ?? '$address'));
  } catch (_) {
    message = SelectableText(failed);
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: message));
}
