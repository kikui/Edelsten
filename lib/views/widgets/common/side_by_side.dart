import 'package:edelsten/views/widgets/common/gradient_background.dart';
import 'package:edelsten/views/widgets/common/reading_order.dart';
import 'package:edelsten/views/widgets/common/sliding_panel.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Sur un écran large, ce que `SlidingPanel` superpose : [picture] à gauche, à
/// qui va la place en plus, et le panneau à lire à droite, toujours ouvert.
///
/// Sur un téléphone couché ([isLowScreen]), c'est au texte que va la place, et
/// rien n'est perdu en marges : chacun va jusqu'aux bords de l'écran.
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
  static double panelWidth(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (!isLowScreen(context)) return (width * 0.45).clamp(400, 600);
    final edges = MediaQuery.paddingOf(context);
    return width - _lowPictureWidth(context) - edges.right;
  }

  /// Au moins l'en-tête de la fiche et ses cinq boutons (272), à côté de
  /// l'encoche s'il y en a une.
  static double _lowPictureWidth(BuildContext context) =>
      MediaQuery.paddingOf(context).left +
      (MediaQuery.sizeOf(context).width * 0.36).clamp(276, 340);

  @override
  Widget build(BuildContext context) =>
      isLowScreen(context) ? _low(context) : _wide(context);

  Widget _low(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        width: _lowPictureWidth(context),
        // L'encoche d'un côté ne prend pas de place de l'autre.
        child: MediaQuery.removePadding(
          context: context,
          removeRight: true,
          child: ReadingOrder(0, child: picture),
        ),
      ),
      Expanded(
        child: ReadingOrder(
          1,
          child: DecoratedBox(
            decoration: const BoxDecoration(gradient: SlidingPanel.gradient),
            child: SafeArea(left: false, child: _content()),
          ),
        ),
      ),
    ],
  );

  Widget _wide(BuildContext context) {
    return GradientBackground(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: ReadingOrder(0, child: picture)),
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
                    child: ReadingOrder(1, child: _panel()),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panel() => Container(
    clipBehavior: Clip.antiAlias,
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(SlidingPanel.radius)),
      gradient: SlidingPanel.gradient,
    ),
    child: _content(top: 10),
  );

  Widget _content({double top = 0}) => Material(
    type: MaterialType.transparency,
    child: Column(
      children: [
        SizedBox(height: top),
        header,
        Expanded(child: panel),
      ],
    ),
  );
}
