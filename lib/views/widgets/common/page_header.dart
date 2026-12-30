import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:material_ui/material_ui.dart';

/// Flèche de retour à gauche, action facultative à droite.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, this.action});

  final Widget? action;

  /// Tout bouton de l'en-tête : son fond le garde visible sur une photo.
  static final ButtonStyle button = IconButton.styleFrom(
    backgroundColor: Palette.veil,
  );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [const BackArrow(), ?action],
        ),
      ),
    );
  }
}

class BackArrow extends StatelessWidget {
  const BackArrow({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Retour',
    style: PageHeader.button,
    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 30),
    onPressed: () => Navigator.maybePop(context),
  );
}
