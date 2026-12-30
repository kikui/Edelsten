import 'package:edelsten/views/widgets/common/gradient_background.dart';
import 'package:edelsten/views/widgets/common/sliding_panel.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

/// Sur un écran large, ce que `SlidingPanel` superpose : [picture] à gauche, à
/// qui va la place en plus, et le panneau à lire à droite, toujours ouvert.
class SideBySide extends StatelessWidget {
  const SideBySide({
    super.key,
    required this.picture,
    required this.header,
    required this.panel,
  });

  final Widget picture;
  final Widget header;
  final Widget panel;

  static const double _margin = 20;

  /// Au-delà, la photo s'éloignerait trop du texte.
  static const double _maxWidth = 1600;

  /// La largeur du panneau : assez pour cinq onglets, sans lignes trop longues.
  static double panelWidth(BuildContext context) =>
      (MediaQuery.sizeOf(context).width * 0.45).clamp(400, 600);

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _side(0, picture)),
              SafeArea(
                left: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    0,
                    _margin,
                    _margin,
                    _margin,
                  ),
                  child: SizedBox(
                    width: panelWidth(context),
                    child: _side(1, _panel()),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Au clavier comme pour un lecteur d'écran, un côté en entier puis l'autre,
  /// plutôt que ligne par ligne à travers les deux.
  Widget _side(double order, Widget child) => Semantics(
    container: true,
    explicitChildNodes: true,
    sortKey: OrdinalSortKey(order),
    child: FocusTraversalGroup(child: child),
  );

  Widget _panel() => Container(
    clipBehavior: Clip.antiAlias,
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(SlidingPanel.radius)),
      gradient: SlidingPanel.gradient,
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          const SizedBox(height: 10),
          header,
          Expanded(child: panel),
        ],
      ),
    ),
  );
}
