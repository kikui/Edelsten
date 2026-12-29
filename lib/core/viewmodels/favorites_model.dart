import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/authentication_service.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/locator.dart';

class FavoritesModel extends StoneListModel {
  final UserRepository _userRepo = locator<UserRepository>();
  final AuthenticationService _auth = locator<AuthenticationService>();

  @override
  Future<List<Stone>> fetchStones() async {
    final favorites = _auth.user?.favorites ?? const <String>[];
    return favorites.isEmpty ? const [] : _userRepo.getUserFavorites(favorites);
  }
}
