import 'package:material_ui/material_ui.dart';

/// L'attente, visible sur le fond bleu nuit et dite par un lecteur d'écran.
class Loading extends StatelessWidget {
  const Loading({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: CircularProgressIndicator(
      color: Colors.white,
      semanticsLabel: 'Chargement',
    ),
  );
}
