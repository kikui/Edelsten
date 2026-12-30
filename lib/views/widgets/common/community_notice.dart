import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:material_ui/material_ui.dart';

/// À montrer partout où la communauté dit ce qu'elle ressent.
class CommunityNotice extends StatelessWidget {
  const CommunityNotice({super.key, required this.isSample});

  /// Vrai si la communauté est inventée.
  final bool isSample;

  @override
  Widget build(BuildContext context) {
    return Text(
      [
        if (isSample) 'Communauté d’exemple : ressentis inventés.',
        'Des impressions personnelles, pas des conseils de santé.',
      ].join('\n'),
      textAlign: TextAlign.center,
      style: const TextStyle(color: Palette.soft, fontSize: 12),
    );
  }
}
