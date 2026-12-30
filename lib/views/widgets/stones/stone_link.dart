import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:material_ui/material_ui.dart';

/// Le nom d'une pierre, au-dessus de ce qui la concerne ; ouvre sa fiche.
class StoneLink extends StatelessWidget {
  const StoneLink(this.stone, {super.key, this.enabled = true});

  final Stone stone;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        disabledForegroundColor: Palette.soft,
      ),
      iconAlignment: IconAlignment.end,
      icon: const Icon(Icons.chevron_right),
      label: Text(
        stone.title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      onPressed: enabled
          ? () => Navigator.pushNamed(context, RoutesNames.stone(stone.id))
          : null,
    ),
  );
}
