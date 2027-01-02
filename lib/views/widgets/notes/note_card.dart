import 'package:edelsten/core/french_date.dart';
import 'package:edelsten/core/models/note.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:edelsten/views/widgets/notes/share_note_button.dart';
import 'package:material_ui/material_ui.dart';

/// Le début d'une note ; la toucher l'ouvre en entier.
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    required this.onDelete,
    this.excerpt,
    this.stoneTitle,
    this.otherName,
    this.onOpenStone,
  });

  final Note note;

  /// Le passage à montrer au lieu du début, après une recherche.
  final String? excerpt;
  final VoidCallback onTap;

  /// Rend faux si la suppression a échoué.
  final Future<bool> Function() onDelete;

  /// La pierre liée, dont le nom part avec la note partagée.
  final String? stoneTitle;

  /// Un autre nom de cette pierre, à côté du premier : celui qu'on a cherché.
  final String? otherName;

  /// Null : la carte ne montre pas la pierre.
  final VoidCallback? onOpenStone;

  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmLoss(
      context,
      title: 'Supprimer cette note ?',
      content: 'Elle ne pourra pas être retrouvée.',
      action: 'Supprimer',
    );
    if (confirmed && !await onDelete()) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Suppression impossible, réessaye.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final stoneTitle = this.stoneTitle;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white12,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  excerpt ?? note.text,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            frenchDate(note.updated),
                            style: const TextStyle(
                              color: Palette.soft,
                              fontSize: 12,
                            ),
                          ),
                          if (stoneTitle != null && onOpenStone != null)
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.link, size: 18),
                              label: Text([stoneTitle, ?otherName].join(' · ')),
                              onPressed: onOpenStone,
                            ),
                        ],
                      ),
                    ),
                    ShareNoteButton(note: note, stoneTitle: stoneTitle),
                    IconButton(
                      tooltip: 'Supprimer la note',
                      color: Colors.white,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
