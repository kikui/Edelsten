import 'package:edelsten/views/widgets/common/page_header.dart';
import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:material_ui/material_ui.dart';

class FavoryButton extends StatelessWidget {
  const FavoryButton({
    super.key,
    required this.stoneTitle,
    required this.isFavory,
    required this.onPressed,
  });

  /// Dite par un lecteur d'écran : une liste a un bouton par pierre.
  final String stoneTitle;
  final bool isFavory;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        label: stoneTitle,
        child: IconButton(
          style: PageHeader.button,
          tooltip: isFavory ? 'Retirer des favoris' : 'Ajouter aux favoris',
          icon: Icon(
            isFavory ? Icons.favorite : Icons.favorite_border,
            color: isFavory ? Palette.rose : Colors.white,
            size: 30,
          ),
          onPressed: onPressed,
        ),
      ),
    );
  }
}
