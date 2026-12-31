import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Une colonne d'un écran rangé côte à côte : au clavier comme pour un lecteur
/// d'écran, elle se lit en entier, à son rang [order], plutôt que ligne par
/// ligne à travers toutes.
class ReadingOrder extends StatelessWidget {
  const ReadingOrder(this.order, {super.key, required this.child});

  final double order;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    sortKey: OrdinalSortKey(order),
    child: FocusTraversalGroup(child: child),
  );
}
