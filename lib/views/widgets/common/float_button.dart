import 'package:material_ui/material_ui.dart';

/// Bouton flottant qui ouvre [route] (un nom de `RoutesNames`).
class FloatButton extends StatelessWidget {
  const FloatButton({
    super.key,
    required this.route,
    required this.color,
    required this.icon,
    required this.tooltip,
    this.argument,
  });

  final String route;
  final Color color;
  final IconData icon;
  final String tooltip;
  final Object? argument;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      backgroundColor: color,
      foregroundColor: Colors.white,
      elevation: 0,
      tooltip: tooltip,
      onPressed: () => Navigator.pushNamed(context, route, arguments: argument),
      child: Icon(icon),
    );
  }
}
