import 'package:edelsten/core/models/note.dart';
import 'package:edelsten/views/widgets/common/share_or_copy.dart';
import 'package:material_ui/material_ui.dart';

/// Envoie une note en entier, avec le nom de sa pierre. Seul endroit d'où le
/// texte d'une note peut quitter l'appli, à part la sauvegarde.
class ShareNoteButton extends StatelessWidget {
  const ShareNoteButton({super.key, required this.note, this.stoneTitle});

  final Note note;

  /// Le nom de la pierre liée, s'il y en a une.
  final String? stoneTitle;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Partager la note',
    color: Colors.white,
    icon: const Icon(Icons.share),
    onPressed: () => shareOrCopy(
      context,
      text: note.sharedText(stoneTitle),
      copied: 'Note copiée.',
      failed: 'Copie impossible. Ouvre la note pour en copier le texte.',
    ),
  );
}
