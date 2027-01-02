import 'package:edelsten/core/commons_file.dart';
import 'package:edelsten/core/community_names.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/name_search.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/commons_lookup.dart';
import 'package:edelsten/core/viewmodels/correction_list_model.dart';
import 'package:edelsten/locator.dart';

/// Les corrections et les photos proposées sur une fiche : les miennes d'abord,
/// puis celles à approuver, puis celles déjà montrées sur la fiche ; dans chaque
/// groupe, les plus approuvées, puis les récentes.
class CorrectionsModel extends CorrectionListModel {
  final UserRepository _userRepo = locator<UserRepository>();

  Stone? _stone;

  /// Le catalogue, pour qu'un autre nom ne soit pas celui d'une autre pierre.
  List<Stone> _catalog = const [];

  bool loading = true;
  bool failed = false;

  /// Le dernier pseudo utilisé, proposé pour la prochaine correction.
  String pseudo = '';

  /// [corrections] sans les photos (autres noms compris), ou les photos seules.
  List<Correction> get facts => [
    for (final correction in corrections)
      if (!correction.isPicture) correction,
  ];
  List<Correction> get pictures => [
    for (final correction in corrections)
      if (correction.isPicture) correction,
  ];

  /// Les photos approuvées, à montrer après celles de la fiche, qui ne les a
  /// pas déjà. Chacune une fois : deux personnes ont pu la proposer au même
  /// moment.
  List<Correction> get adoptedPictures {
    final adopted = [
      for (final picture in pictures)
        if (picture.adopted && !picture.isShipped(_stone!)) picture,
    ]..sort(_byApprovals);
    final seen = <String>{};
    return [
      for (final picture in adopted)
        if (seen.add(picture.source)) picture,
    ];
  }

  /// Les autres noms approuvés, à montrer avec ceux de la fiche.
  List<Correction> get adoptedNames => usableNames(_catalog, corrections);

  /// Ce qui empêche de proposer [name], mis en forme par [StoneRequest.clean],
  /// comme autre nom de la pierre, ou null.
  String? nameProblem(String name) {
    if (name.isEmpty) return null;
    final problem = StoneRequest.problemOf(name);
    if (problem != null) return problem;
    if (name.length < Correction.minNameLength ||
        name.length > Correction.maxNameLength) {
      return 'Un nom de ${Correction.minNameLength} à '
          '${Correction.maxNameLength} caractères.';
    }
    final key = searchKey(name);
    bool same(String other) => searchKey(other) == key;
    bool has(Stone stone) => [stone.title, ...stone.otherNames].any(same);
    if (has(_stone!) || adoptedNames.any((other) => same(other.value))) {
      return 'La pierre porte déjà ce nom.';
    }
    for (final other in _catalog) {
      if (other.id != _stone!.id && has(other)) {
        return 'C’est déjà un nom d’une autre pierre : ${other.title}.';
      }
    }
    final proposed = corrections.any(
      (other) => other.field == StoneField.otherNames && same(other.value),
    );
    return proposed ? 'Ce nom est déjà proposé : approuve-le.' : null;
  }

  /// La photo d'un lien collé, prête à proposer. Échoue comme [CommonsLookup],
  /// aussi si elle est déjà là.
  Future<CommonsPicture> findPicture(CommonsFile file) async {
    final found = await locator<CommonsLookup>()(file);
    if (_stone!.hasPicture(found.file) ||
        adoptedPictures.any((other) => other.source == found.file.url)) {
      throw const PictureProblem('Cette photo est déjà sur la fiche.');
    }
    if (pictures.any((other) => other.source == found.file.url)) {
      throw const PictureProblem(
        'Cette photo est déjà proposée : approuve-la.',
      );
    }
    return found;
  }

  /// Lit les corrections la première fois que l'onglet s'ouvre : en ligne,
  /// chaque lecture compte, et tout le monde n'ouvre pas le résumé ou les
  /// photos. N'avertit pas tout de suite : appelé pendant la construction de
  /// l'onglet.
  Future<void> open(Stone stone) async {
    if (_stone != null) return;
    _stone = stone;
    await _load();
  }

  Future<void> retry() async {
    loading = true;
    failed = false;
    notifyListeners();
    await _load();
  }

  Future<void> _load() async {
    try {
      corrections = _ordered(await correctionRepo.getCorrections(_stone!.id));
    } catch (_) {
      failed = true;
    }
    try {
      _catalog = await locator<StoneRepository>().getAllStones();
    } catch (_) {
      // Sans lui, aucun autre nom ne se montre ni ne se refuse.
    }
    try {
      pseudo = await _userRepo.getPseudo();
    } catch (_) {
      // Il sera à retaper.
    }
    loading = false;
    notifyListeners();
  }

  static int _group(Correction correction) => correction.mine
      ? 0
      : correction.adopted
      ? 2
      : 1;

  static List<Correction> _ordered(List<Correction> corrections) =>
      [...corrections]..sort((a, b) {
        final byGroup = _group(a).compareTo(_group(b));
        return byGroup != 0 ? byGroup : _byApprovals(a, b);
      });

  static int _byApprovals(Correction a, Correction b) {
    final byApprovals = b.approvals.compareTo(a.approvals);
    return byApprovals != 0 ? byApprovals : b.date.compareTo(a.date);
  }

  /// La correction à montrer sous une donnée de la fiche, ou null : la plus
  /// approuvée, si elle dit autre chose que la fiche.
  Correction? adoptedFor(StoneField field) {
    final adopted = [
      for (final correction in corrections)
        if (correction.field == field &&
            correction.adopted &&
            !correction.isShipped(_stone!))
          correction,
    ]..sort(_byApprovals);
    return adopted.firstOrNull;
  }

  /// Vrai si j'ai déjà une correction sur cette donnée.
  bool hasMine(StoneField field) => corrections.any(
    (correction) => correction.mine && correction.field == field,
  );

  Future<bool> propose({
    required StoneField field,
    required String value,
    required String source,
    required String author,
    String license = '',
  }) async {
    final Correction proposed;
    try {
      proposed = await correctionRepo.propose(
        stoneId: _stone!.id,
        field: field,
        value: value.trim(),
        source: source,
        author: author.trim(),
        license: license,
      );
    } catch (_) {
      return false;
    }
    corrections = [proposed, ...corrections];
    pseudo = proposed.author;
    notifyListeners();
    try {
      await _userRepo.savePseudo(pseudo);
    } catch (_) {
      // La correction est proposée, seul le pseudo sera à retaper.
    }
    return true;
  }
}
