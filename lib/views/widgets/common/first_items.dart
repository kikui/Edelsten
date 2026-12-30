import 'package:material_ui/material_ui.dart';

/// Les [shown] premiers d'une liste, puis les autres à la demande. Sous une
/// `PageStorageKey`, reste dépliée même reconstruite après un défilement.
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
  late bool _all =
      PageStorage.maybeOf(context)?.readState(context) as bool? ?? false;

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
            onPressed: () {
              setState(() => _all = true);
              PageStorage.maybeOf(context)?.writeState(context, true);
            },
            child: Text(widget.more(others)),
          ),
      ],
    );
  }
}
