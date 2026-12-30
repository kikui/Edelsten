import 'package:flutter/widgets.dart';

/// Un écran d'ordinateur, ou une tablette couchée : de quoi ranger côte à côte.
/// La hauteur écarte un téléphone couché, large lui aussi (jusqu'à 960 sur 450).
bool isWideScreen(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= 900 && size.height >= 500;
}

/// La largeur d'une page à lire ou à remplir, marges comprises : au-delà, les
/// lignes sont trop longues.
const double readableWidth = 640;

/// Les marges d'une page qui défile : [padding] sur un téléphone ; sur un écran
/// large, de quoi garder son contenu au milieu, sur [maxWidth].
///
/// Des marges plutôt qu'une liste étroite : la molette défile ainsi partout,
/// même à côté du texte. La page doit occuper toute la largeur de la fenêtre.
EdgeInsets readablePadding(
  BuildContext context,
  EdgeInsets padding, {
  double maxWidth = readableWidth,
}) {
  if (!isWideScreen(context)) return padding;
  final side = (MediaQuery.sizeOf(context).width - maxWidth) / 2;
  return padding + EdgeInsets.symmetric(horizontal: side);
}

/// Une page étroite même sur une tablette debout ou un téléphone couché. Sur un
/// écran large, elle prend toute la place : à [readablePadding] de la resserrer.
class NarrowPage extends StatelessWidget {
  const NarrowPage({super.key, required this.maxWidth, required this.child});

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isWideScreen(context) ? double.infinity : maxWidth,
      ),
      child: child,
    ),
  );
}
