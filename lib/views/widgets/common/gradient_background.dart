import 'package:material_ui/material_ui.dart';

/// Le fond bleu nuit de tous les écrans.
class GradientBackground extends StatelessWidget {
  const GradientBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF021534), Color(0xFF445269)],
        ),
      ),
      child: SizedBox.expand(child: child),
    );
  }
}
