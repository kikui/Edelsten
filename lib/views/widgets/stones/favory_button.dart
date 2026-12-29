import 'package:material_ui/material_ui.dart';

class FavoryButton extends StatelessWidget {
  const FavoryButton({
    super.key,
    required this.isFavory,
    required this.onPressed,
  });

  final bool isFavory;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: isFavory ? 'Retirer des favoris' : 'Ajouter aux favoris',
      icon: Icon(
        isFavory ? Icons.favorite : Icons.favorite_border,
        color: isFavory ? Colors.red : Colors.white,
        size: 30,
      ),
      onPressed: onPressed,
    );
  }
}
