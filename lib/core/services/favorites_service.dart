import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/locator.dart';

/// Les favoris, partagés par tous les écrans.
class FavoritesService {
  final UserRepository _userRepository = locator<UserRepository>();
  Set<String>? _stoneIds;

  bool get loaded => _stoneIds != null;

  bool contains(String stoneId) => _stoneIds?.contains(stoneId) ?? false;

  /// Lit les favoris s'ils ne le sont pas encore. En cas d'échec, [loaded]
  /// reste faux et le prochain appel réessaie.
  Future<void> load() async {
    if (loaded) return;
    try {
      final stoneIds = await _userRepository.getFavorites();
      // Un autre écran a pu finir de les lire entre-temps.
      _stoneIds ??= stoneIds;
    } catch (_) {
      // Voir [loaded].
    }
  }

  /// Ajoute ou retire la pierre. Visible tout de suite, puis annulé si
  /// l'enregistrement échoue.
  Future<void> toggle(String stoneId) async {
    // Jamais d'écriture sans avoir lu : elle effacerait les favoris existants.
    if (!loaded) await load();
    final stoneIds = _stoneIds;
    if (stoneIds == null) return;
    _flip(stoneIds, stoneId);
    try {
      await _userRepository.saveFavorites({...stoneIds});
    } catch (_) {
      _flip(stoneIds, stoneId);
    }
  }

  void _flip(Set<String> stoneIds, String stoneId) {
    if (!stoneIds.remove(stoneId)) stoneIds.add(stoneId);
  }
}
