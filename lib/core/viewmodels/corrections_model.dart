import 'package:edelsten/core/commons_file.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/commons_lookup.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';

/// Les corrections et les photos proposées sur une fiche. Les actions rendent
/// faux en cas d'échec, après avoir remis l'écran dans l'état d'avant.
class CorrectionsModel extends BaseModel {
  final CorrectionRepository _correctionRepo = locator<CorrectionRepository>();
  final UserRepository _userRepo = locator<UserRepository>();
  final Set<String> _approving = {};

  Stone? _stone;

  /// Les miennes d'abord, puis celles à approuver, puis celles déjà montrées
  /// sur la fiche ; dans chaque groupe, les plus approuvées, puis les récentes.
  List<Correction> corrections = const [];
  bool loading = true;
  bool failed = false;

  /// Le dernier pseudo utilisé, proposé pour la prochaine correction.
  String pseudo = '';

  /// [corrections] sans les photos, ou les photos seules.
  List<Correction> get facts => [
    for (final correction in corrections)
      if (!correction.isPicture) correction,
  ];
  List<Correction> get pictures => [
    for (final correction in corrections)
      if (correction.isPicture) correction,
  ];

  /// Les photos approuvées, à montrer après celles de la fiche, qui ne les a
  /// pas déjà.
  List<Correction> get adoptedPictures {
    final shipped = _shippedPictures;
    return [
      for (final picture in pictures)
        if (picture.adopted &&
            !shipped.contains(CommonsFile.parse(picture.source)))
          picture,
    ]..sort(_byApprovals);
  }

  Set<CommonsFile?> get _shippedPictures => {
    for (final picture in _stone?.pictures ?? const <StonePicture>[])
      CommonsFile.parse(picture.url),
  };

  /// La photo d'un lien collé, prête à proposer. Échoue comme [CommonsLookup],
  /// aussi si elle est déjà là.
  Future<CommonsPicture> findPicture(CommonsFile file) async {
    final found = await locator<CommonsLookup>()(file);
    if (_shippedPictures.contains(found.file)) {
      throw const PictureProblem('Cette photo est déjà sur la fiche.');
    }
    if (pictures.any((other) => other.source == found.file.url)) {
      throw const PictureProblem(
        'Cette photo est déjà proposée : approuve-la.',
      );
    }
    return found;
  }

  bool get isSample => _correctionRepo.isSample;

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
      corrections = _ordered(await _correctionRepo.getCorrections(_stone!.id));
    } catch (_) {
      failed = true;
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
            correction.value != field.of(_stone!))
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
      proposed = await _correctionRepo.propose(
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

  Future<bool> delete(Correction correction) =>
      _removeAfter(correction, _correctionRepo.delete);

  /// Signalée, elle disparaît tout de suite de mon écran.
  Future<bool> report(Correction correction) =>
      _removeAfter(correction, _correctionRepo.report);

  Future<bool> _removeAfter(
    Correction correction,
    Future<void> Function(Correction) action,
  ) async {
    try {
      await action(correction);
    } catch (_) {
      return false;
    }
    corrections = [
      for (final other in corrections)
        if (other.id != correction.id) other,
    ];
    notifyListeners();
    return true;
  }

  /// Visible tout de suite, sans changer l'ordre sous le doigt.
  Future<bool> toggleApproval(Correction correction) async {
    // Une à la fois par correction : la seconde partirait d'un compte faux.
    if (correction.mine || !_approving.add(correction.id)) return true;
    final approved = !correction.approved;
    _replace(correction.withApproval(approved));
    try {
      await _correctionRepo.setApproval(correction, approved: approved);
      return true;
    } catch (_) {
      _replace(correction);
      return false;
    } finally {
      _approving.remove(correction.id);
    }
  }

  void _replace(Correction correction) {
    corrections = [
      for (final other in corrections)
        other.id == correction.id ? correction : other,
    ];
    notifyListeners();
  }
}
