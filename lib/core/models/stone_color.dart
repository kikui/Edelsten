/// Les couleurs du filtre, dans l'ordre où il les montre. Le catalogue les
/// désigne par leur nom ici (`"colors": ["rouge"]`).
enum StoneColor {
  rouge('Rouge', 0xFFC62828),
  rose('Rose', 0xFFF48FB1),
  orange('Orange', 0xFFEF6C00),
  jaune('Jaune', 0xFFFBC02D),
  vert('Vert', 0xFF2E7D32),
  bleu('Bleu', 0xFF1565C0),
  violet('Violet', 0xFF7B1FA2),
  brun('Brun', 0xFF6D4C41),
  noir('Noir', 0xFF111111),
  gris('Gris', 0xFF8A8A8A),
  blanc('Blanc', 0xFFFFFFFF),
  incolore('Incolore', 0x00FFFFFF);

  const StoneColor(this.label, this.argb);

  final String label;
  final int argb;
}
