import 'package:edelsten/core/commons_file.dart';
import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/models/stone_field.dart';
import 'package:edelsten/core/models/stone_picture.dart';
import 'package:edelsten/core/name_search.dart';

/// Ce qu'une personne propose de lire à la place d'une donnée de la fiche, avec
/// la page qui le dit. Une seule par personne et par donnée.
///
/// Une photo proposée en est une aussi, sur [StoneField.picture] : approuvée,
/// signalée et supprimée de la même façon.
class Correction {
  const Correction({
    required this.id,
    required this.stoneId,
    required this.field,
    required this.value,
    required this.source,
    this.license = '',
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
      license = '',
      author = '',
      date = DateTime.fromMillisecondsSinceEpoch(0),
      approvals = 1,
      approved = true,
      mine = false,
      hidden = false,
      gone = true;

  static const int maxValueLength = 500;
  static const int maxSourceLength = 300;

  /// Les bornes d'un autre nom, recopiées dans les règles Firestore.
  static const int minNameLength = 2;
  static const int maxNameLength = 40;

  /// Approuvée par autant de personnes, sans compter son auteur, elle se montre
  /// sur la fiche, sous la donnée livrée, qui reste.
  static const int minApprovals = 3;

  final String id;
  final String stoneId;
  final StoneField field;

  /// Ce qu'il faudrait lire ; pour une photo, le nom de son auteur.
  final String value;

  /// L'adresse d'un site de `SourceUrl.sites` ; pour une photo, celle de sa page
  /// sur Commons ([CommonsFile.url]).
  final String source;

  /// La licence d'une photo ; vide pour une donnée.
  final String license;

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

  bool get isPicture => field == StoneField.picture;

  /// La photo proposée et son crédit ; null pour une donnée.
  StonePicture? get picture {
    if (!isPicture) return null;
    final photo = CommonsFile.parse(source);
    return photo == null
        ? StonePicture(file: '', author: value, license: license, url: source)
        : StonePicture.commons(photo, author: value, license: license);
  }

  bool get adopted => !hidden && approvals >= minApprovals;

  /// Vrai si la fiche livrée le dit déjà, porte déjà ce nom, ou a déjà cette
  /// photo.
  bool isShipped(Stone stone) => switch (field) {
    StoneField.picture => stone.hasPicture(CommonsFile.parse(source)),
    StoneField.otherNames => [
      stone.title,
      ...stone.otherNames,
    ].any((name) => searchKey(name) == searchKey(value)),
    _ => value == field.of(stone),
  };

  /// La même, avec ou sans mon approbation.
  Correction withApproval(bool approved) => Correction(
    id: id,
    stoneId: stoneId,
    field: field,
    value: value,
    source: source,
    license: license,
    author: author,
    date: date,
    approvals: approvals + (approved ? 1 : 0) - (this.approved ? 1 : 0),
    approved: approved,
    mine: mine,
    hidden: hidden,
  );
}
