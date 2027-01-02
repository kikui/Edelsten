import 'package:edelsten/core/community_names.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/services/community_names.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';

/// Des pierres qu'on cherche par leur nom, y compris ceux de la communauté. Ils
/// ne sont lus qu'à la première recherche : en ligne, chaque lecture compte.
mixin NamedStones on BaseModel {
  List<Stone> _stones = const [];
  List<Correction> _names = const [];
  bool _namesWanted = false;

  List<Stone> get stones => _stones;
  set stones(List<Stone> stones) => _stones = addNames(stones, _names);

  /// Les lit, ou les relit après un échec ou une approbation ; le dépôt garde
  /// ce qui n'a pas à l'être.
  Future<void> readNames() async {
    _namesWanted = true;
    final names = await readCommunityNames();
    if (names == null) return;
    _names = names;
    _stones = addNames(_stones, names);
    notifyListeners();
  }

  /// Vrai dès qu'ils ont été demandés.
  bool get namesWanted => _namesWanted;
}
