import 'package:shared_preferences/shared_preferences.dart';

/// Ce que l'utilisateur garde sur son appareil. Il n'y a pas de compte : une
/// installation (ou un navigateur) vaut un utilisateur.
class UserRepository {
  static const String favoritesKey = 'favorites';

  // Ouvert au premier usage : l'appli doit démarrer même sans stockage.
  late final SharedPreferencesAsync _store = SharedPreferencesAsync();

  /// Identifiants des pierres favorites.
  Future<Set<String>> getFavorites() async => {
    ...?await _store.getStringList(favoritesKey),
  };

  Future<void> saveFavorites(Set<String> stoneIds) =>
      _store.setStringList(favoritesKey, stoneIds.toList());
}
