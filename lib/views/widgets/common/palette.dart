import 'package:material_ui/material_ui.dart';

/// Les couleurs des écrans bleu nuit. Chacune se lit sur le point le plus clair
/// du fond (`GradientBackground`), contrôlé par `test/views/readability_test.dart`.
abstract final class Palette {
  static const Color night = Color(0xFF182132);

  /// Ce qui ressort : titres de la fiche, boutons principaux, choix fait. Clair,
  /// donc avec du texte [night] dessus, jamais blanc.
  static const Color rose = Color(0xFFFFB3C7);

  /// Le texte secondaire, lisible aussi sur un panneau (`CommunityPanel`).
  static const Color soft = Color(0xE0FFFFFF);

  /// À poser sur une photo, même blanche, sous un texte ou un bouton blanc.
  static const Color veil = Color(0xB8182132);
}
