import 'dart:math';

import 'package:edelsten/views/widgets/common/heading.dart';
import 'package:edelsten/views/widgets/common/reading_order.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Un formulaire en pleine page : [fields] qui défilent, puis son bouton.
///
/// Sur un téléphone couché ([isLowScreen]), le clavier ne laisse qu'une centaine
/// de pixels de haut. La croix passe à gauche et le bouton à droite, toujours
/// visibles, et les champs prennent toute la hauteur.
class FormPage extends StatelessWidget {
  const FormPage({
    super.key,
    required this.title,
    required this.fields,
    required this.action,
    required this.onAction,
    this.message,
    this.failed = false,
    this.footnote,
  });

  final String title;
  final List<Widget> fields;

  /// Le texte du bouton, et ce qu'il fait ; null, il est désactivé.
  final String action;
  final VoidCallback? onAction;

  /// Ce qu'il reste à faire avant d'appuyer ou, si [failed], ce qui a échoué.
  final String? message;
  final bool failed;

  /// Tout en bas des champs.
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final low = isLowScreen(context);
    final button = FilledButton(
      style: FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
      onPressed: onAction,
      child: FittedBox(fit: BoxFit.scaleDown, child: Text(action)),
    );
    // Couché ou debout, les champs gardent la même place dans cet arbre :
    // tourner le téléphone ne ferme ni le clavier ni ne perd le curseur.
    return Scaffold(
      appBar: low ? null : AppBar(leading: _close(context), title: Text(title)),
      body: SafeArea(
        child: FormColumns(
          leading: low ? _close(context) : null,
          fields: ListView(
            padding: low
                ? const EdgeInsets.all(8)
                : readablePadding(context, const EdgeInsets.all(20)),
            children: [
              if (low)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Heading(title, style: Heading.light),
                )
              else
                const SizedBox.shrink(),
              ...fields,
              if (!low) ...[
                const SizedBox(height: 12),
                if (_message(context) case final message?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: message,
                  ),
                button,
              ],
              if (footnote case final footnote?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    footnote,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          side: low
              ? ListView(
                  padding: const EdgeInsets.all(8),
                  children: [
                    button,
                    if (_message(context) case final message?)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: message,
                      ),
                  ],
                )
              : null,
        ),
      ),
    );
  }

  Widget _close(BuildContext context) => IconButton(
    tooltip: 'Fermer',
    icon: const Icon(Icons.close),
    onPressed: () => Navigator.maybePop(context),
  );

  Widget? _message(BuildContext context) => message == null
      ? null
      : Semantics(
          container: true,
          liveRegion: true,
          child: Text(
            message!,
            textAlign: TextAlign.center,
            style: failed
                ? TextStyle(color: Theme.of(context).colorScheme.error)
                : null,
          ),
        );
}

/// Un formulaire sur un téléphone couché : [leading] à gauche (la croix, ou la
/// flèche de retour), [fields] sur toute la hauteur, [side] à droite, toujours
/// visible. Debout, seulement [fields], à la même place dans l'arbre.
///
/// Tourner le téléphone ramène à l'écran le curseur du champ choisi : Flutter ne
/// le fait que si le clavier grandit, et celui d'un téléphone couché est plus bas.
class FormColumns extends StatefulWidget {
  const FormColumns({
    super.key,
    this.leading,
    required this.fields,
    this.side,
    this.sideWidth,
  });

  final Widget? leading;
  final Widget fields;
  final Widget? side;

  /// Null : de quoi écrire un bouton.
  final double? sideWidth;

  @override
  State<FormColumns> createState() => _FormColumnsState();
}

class _FormColumnsState extends State<FormColumns> {
  bool? _low;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final low = isLowScreen(context);
    if (_low != null && _low != low) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showCaret());
    }
    _low = low;
  }

  void _showCaret() {
    final focused = FocusManager.instance.primaryFocus?.context;
    final field = focused?.findAncestorStateOfType<EditableTextState>();
    // Un champ d'un autre écran, ouvert par-dessus, n'est pas le nôtre.
    if (!mounted ||
        field == null ||
        field.context.findAncestorStateOfType<_FormColumnsState>() != this) {
      return;
    }
    final selection = field.textEditingValue.selection;
    if (!selection.isValid) return;
    field.bringIntoView(selection.extent);
    // Avec le bord du champ, comme Flutter quand on tape.
    final text = field.renderEditable;
    text.showOnScreen(
      rect: field.widget.scrollPadding.inflateRect(
        text.getLocalRectForCaret(selection.extent),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.leading case final leading?)
        ReadingOrder(
          0,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(padding: const EdgeInsets.all(4), child: leading),
          ),
        ),
      Expanded(
        key: const ValueKey('fields'),
        child: ReadingOrder(1, child: widget.fields),
      ),
      if (widget.side case final side?)
        ReadingOrder(
          2,
          child: SizedBox(
            width: widget.sideWidth ?? _buttonWidth(context),
            child: side,
          ),
        ),
    ],
  );

  /// Même en grand texte, sans trop prendre aux champs.
  double _buttonWidth(BuildContext context) => min(
    max(160, MediaQuery.textScalerOf(context).scale(160)),
    MediaQuery.sizeOf(context).width * 0.36,
  );
}
