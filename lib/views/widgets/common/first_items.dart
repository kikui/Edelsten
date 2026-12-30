import 'package:material_ui/material_ui.dart';

/// Les [shown] premiers d'une liste, puis les autres à la demande.
class FirstItems extends StatefulWidget {
  const FirstItems({
    super.key,
    required this.children,
    required this.more,
    this.shown = 3,
  });

  final List<Widget> children;

  /// Le texte du bouton, d'après le nombre de ceux qui restent.
  final String Function(int others) more;
  final int shown;

  @override
  State<FirstItems> createState() => _FirstItemsState();
}

class _FirstItemsState extends State<FirstItems> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final children = widget.children;
    final others = _all ? 0 : children.length - widget.shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...children.take(_all ? children.length : widget.shown),
        if (others > 0)
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(14),
            ),
            onPressed: () => setState(() => _all = true),
            child: Text(widget.more(others)),
          ),
      ],
    );
  }
}
