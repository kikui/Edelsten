import 'package:edelsten/routes/routes_names.dart';
import 'package:flutter/widgets.dart';

/// Ouvre la fiche d'une pierre, [opened] étant celles déjà ouvertes dessous.
///
/// Une pierre n'a qu'une fiche ouverte : y revenir plutôt que d'en empiler une
/// seconde, dont les votes manqueraient à la première.
void openStone(BuildContext context, String stoneId, List<String> opened) {
  if (opened.contains(stoneId)) {
    Navigator.popUntil(
      context,
      (open) =>
          open.isFirst || RoutesNames.stoneIdOf(open.settings.name) == stoneId,
    );
  } else {
    Navigator.pushNamed(context, RoutesNames.stone(stoneId), arguments: opened);
  }
}
