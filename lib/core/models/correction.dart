import 'package:edelsten/core/models/stone_field.dart';

/// Ce qu'une personne propose de lire à la place d'une donnée de la fiche, avec
/// la page qui le dit. Une seule par personne et par donnée.
class Correction {
  const Correction({
    required this.id,
    required this.stoneId,
    required this.field,
    required this.value,
    required this.source,
    required this.author,
    required this.date,
    this.approvals = 0,
    this.approved = false,
    this.mine = false,
    this.hidden = false,
  }) : gone = false;

  /// Approuvée, mais plus à montrer (voir [gone]).
  Correction.gone({required this.id, required this.stoneId})
    : field = StoneField.description,
      value = '',
      source = '',
      author = '',
      date = DateTime.fromMillisecondsSinceEpoch(0),
      approvals = 1,
      approved = true,
      mine = false,
      hidden = false,
      gone = true;

  static const int maxValueLength = 500;
  static const int maxSourceLength = 300;

  /// Approuvée par autant de personnes, sans compter son auteur, elle se montre
  /// sur la fiche, sous la donnée livrée, qui reste.
  static const int minApprovals = 3;

  final String id;
  final String stoneId;
  final StoneField field;
  final String value;

  /// L'adresse d'un site de `SourceUrl.sites`.
  final String source;

  /// Un simple pseudo.
  final String author;
  final DateTime date;

  /// Combien de personnes l'approuvent, moi compris.
  final int approvals;

  /// Vrai si je l'approuve.
  final bool approved;

  /// Vrai si c'est la mienne : je peux la supprimer, pas l'approuver.
  final bool mine;

  /// Vrai si les signalements l'ont masquée : son auteur seul la voit encore.
  final bool hidden;

  /// Vrai si je l'ai approuvée puis que son auteur l'a supprimée, que je l'ai
  /// signalée ou que les signalements l'ont masquée. Mon approbation se retire
  /// encore ; [field] ne veut rien dire, les textes sont vides. Seulement dans
  /// `getMine`.
  final bool gone;

  bool get adopted => !hidden && approvals >= minApprovals;

  /// La même, avec ou sans mon approbation.
  Correction withApproval(bool approved) => Correction(
    id: id,
    stoneId: stoneId,
    field: field,
    value: value,
    source: source,
    author: author,
    date: date,
    approvals: approvals + (approved ? 1 : 0) - (this.approved ? 1 : 0),
    approved: approved,
    mine: mine,
    hidden: hidden,
  );
}
