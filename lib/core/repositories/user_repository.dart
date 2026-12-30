import 'package:shared_preferences/shared_preferences.dart';

/// Ce que l'utilisateur garde sur son appareil. Il n'y a pas de compte : une
/// installation (ou un navigateur) vaut un utilisateur.
class UserRepository {
  static const String favoritesKey = 'favorites';
  static const String pseudoKey = 'pseudo';
  static const String installHiddenKey = 'installHidden';

  // Ouvert au premier usage : l'appli doit démarrer même sans stockage.
  late final SharedPreferencesAsync _store = SharedPreferencesAsync();

  /// Identifiants des pierres favorites.
  Future<Set<String>> getFavorites() async => {
    ...?await _store.getStringList(favoritesKey),
  };

  Future<void> saveFavorites(Set<String> stoneIds) =>
      _store.setStringList(favoritesKey, stoneIds.toList());

  /// Le dernier pseudo utilisé pour écrire, ou une chaîne vide.
  Future<String> getPseudo() async => await _store.getString(pseudoKey) ?? '';

  Future<void> savePseudo(String pseudo) => _store.setString(pseudoKey, pseudo);

  /// Vrai si l'accueil ne doit plus proposer d'installer l'appli.
  Future<bool> isInstallHidden() async =>
      await _store.getBool(installHiddenKey) ?? false;

  Future<void> hideInstall() => _store.setBool(installHiddenKey, true);
}
