import 'package:flutter/widgets.dart';

/// Un écran d'ordinateur, ou une tablette couchée : de quoi ranger côte à côte.
/// La hauteur écarte un téléphone couché, large lui aussi (jusqu'à 960 sur 450).
bool isWideScreen(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= 900 && size.height >= 500;
}
