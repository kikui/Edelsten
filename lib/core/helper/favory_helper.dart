import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/authentication_service.dart';
import 'package:edelsten/locator.dart';

class FavoryHelper {
  final AuthenticationService _auth = locator<AuthenticationService>();
  final UserRepository _userRepo = locator<UserRepository>();

  bool isFavory(String stoneId) =>
      _auth.user?.favorites.contains(stoneId) ?? false;

  /// Ajoute ou retire la pierre des favoris. Visible tout de suite, puis
  /// annulé si l'enregistrement échoue.
  Future<void> toggleFavory(String stoneId) async {
    final user = _auth.user;
    if (user == null) return;
    final wasFavory = isFavory(stoneId);
    _setLocal(stoneId, !wasFavory);
    try {
      if (wasFavory) {
        await _userRepo.deleteFavory(user, stoneId);
      } else {
        await _userRepo.addFavory(user, stoneId);
      }
    } catch (_) {
      _setLocal(stoneId, wasFavory);
    }
  }

  void _setLocal(String stoneId, bool favory) {
    final favorites = _auth.user?.favorites;
    favorites?.remove(stoneId);
    if (favory) favorites?.add(stoneId);
  }
}
