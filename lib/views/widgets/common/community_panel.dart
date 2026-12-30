import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:material_ui/material_ui.dart';

/// Le cadre de ce qu'une personne a écrit ; entouré si c'est moi.
class CommunityPanel extends StatelessWidget {
  const CommunityPanel({super.key, required this.mine, required this.children});

  final bool mine;
  final List<Widget> children;

  static const TextStyle small = TextStyle(color: Palette.soft, fontSize: 12);

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white12,
      borderRadius: BorderRadius.circular(16),
      border: mine ? Border.all(color: Colors.white54) : null,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}
