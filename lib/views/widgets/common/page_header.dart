import 'package:material_ui/material_ui.dart';

/// Flèche de retour à gauche, action facultative à droite.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, this.action});

  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Retour',
              icon: const Icon(
                Icons.arrow_back_ios_new,
                color: Colors.white,
                size: 30,
              ),
              onPressed: () => Navigator.maybePop(context),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}
