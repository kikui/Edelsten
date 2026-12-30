import 'package:material_ui/material_ui.dart';

/// Un panneau posé en bas de [body], qu'on agrandit ou réduit en tirant (ou en
/// touchant) sa poignée, ou au doigt : lire plus bas l'agrandit, tirer encore
/// une fois revenu en haut le réduit.
class SlidingPanel extends StatefulWidget {
  const SlidingPanel({
    super.key,
    required this.minHeight,
    required this.maxHeight,
    required this.header,
    required this.panel,
    required this.body,
    this.caption = const SizedBox.shrink(),
  });

  final double minHeight;
  final double maxHeight;
  final Widget header;
  final Widget panel;
  final Widget body;

  /// Sur [body], dans ce que le panneau en laisse voir. Va [radius] sous lui,
  /// jusque dans ses coins arrondis.
  final Widget caption;

  static const double radius = 30;

  static const Gradient gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF080B12), Color(0xFF445269)],
  );

  @override
  State<SlidingPanel> createState() => _SlidingPanelState();
}

class _SlidingPanelState extends State<SlidingPanel>
    with SingleTickerProviderStateMixin {
  // 0 : réduit ; 1 : agrandi.
  late final AnimationController _opening = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );

  double get _height =>
      widget.minHeight + (widget.maxHeight - widget.minHeight) * _opening.value;

  void _drag(DragUpdateDetails details) {
    final range = widget.maxHeight - widget.minHeight;
    if (range > 0) _opening.value -= details.delta.dy / range;
  }

  void _settle(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final open = velocity.abs() > 300 ? velocity < 0 : _opening.value > 0.5;
    _opening.animateTo(open ? 1 : 0);
  }

  /// Sans cela, un petit téléphone ne laisserait que quelques lignes à lire à qui
  /// ne pense pas à la poignée. Le doigt seulement : ni la molette, ni un
  /// défilement que l'appli fait elle-même.
  bool _follow(ScrollNotification scroll) {
    if (scroll.metrics.axis != Axis.vertical) return false;
    final (details, delta) = switch (scroll) {
      ScrollUpdateNotification(:final dragDetails, :final scrollDelta) => (
        dragDetails,
        scrollDelta ?? 0,
      ),
      OverscrollNotification(:final dragDetails, :final overscroll) => (
        dragDetails,
        overscroll,
      ),
      _ => (null, 0.0),
    };
    if (details == null) return false;
    if (delta > 0) {
      _opening.animateTo(1);
    } else if (delta < 0 &&
        (scroll is OverscrollNotification || scroll.metrics.outOfRange)) {
      _opening.animateTo(0);
    }
    return false;
  }

  void _toggle() => _opening.animateTo(_opening.value > 0.5 ? 0 : 1);

  @override
  void dispose() {
    _opening.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: widget.body),
        AnimatedBuilder(
          animation: _opening,
          builder: (context, child) => Positioned.fill(
            bottom: _height - SlidingPanel.radius,
            child: child!,
          ),
          child: widget.caption,
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedBuilder(
            animation: _opening,
            builder: (context, child) =>
                SizedBox(height: _height, child: child),
            child: _panel(),
          ),
        ),
      ],
    );
  }

  Widget _panel() {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SlidingPanel.radius),
        ),
        gradient: SlidingPanel.gradient,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: _drag,
              onVerticalDragEnd: _settle,
              child: Column(
                children: [
                  Semantics(
                    button: true,
                    label: 'Agrandir ou réduire la fiche',
                    child: InkWell(
                      onTap: _toggle,
                      child: const SizedBox(
                        height: 44,
                        width: double.infinity,
                        child: Center(
                          child: SizedBox(
                            width: 40,
                            height: 4,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white54,
                                borderRadius: BorderRadius.all(
                                  Radius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  widget.header,
                ],
              ),
            ),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: _follow,
                child: widget.panel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
