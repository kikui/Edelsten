import 'package:edelsten/views/widgets/common/confirm_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Autour d'un formulaire : demande avant de quitter si [unsaved], que ce soit
/// par la croix (`Navigator.maybePop`), Échap ou le retour du téléphone.
class UnsavedGuard extends StatelessWidget {
  const UnsavedGuard({
    super.key,
    required this.unsaved,
    required this.child,
    this.locked = false,
    this.title = 'Quitter sans publier\u00a0?',
    this.content = 'Ce que tu viens de remplir sera perdu.',
  });

  final bool unsaved;

  /// Rien ne ferme la page : elle va le faire elle-même.
  final bool locked;
  final String title;
  final String content;
  final Widget child;

  Future<void> _ask(BuildContext context) async {
    if (locked) return;
    final abandoned = await confirmLoss(
      context,
      title: title,
      content: content,
      action: 'Quitter',
      keep: 'Rester',
    );
    if (abandoned && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !unsaved && !locked,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _ask(context);
    },
    child: child,
  );
}
