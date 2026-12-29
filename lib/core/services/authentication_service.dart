import 'dart:async';

import 'package:edelsten/core/models/user.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:rxdart/rxdart.dart';

class AuthenticationService {
  final UserRepository _userRepository = locator<UserRepository>();
  final BehaviorSubject<User?> _users = BehaviorSubject.seeded(null);
  StreamSubscription<User?>? _userSubscription;

  /// L'utilisateur connecté, ou null ; suit les changements dans la base.
  Stream<User?> get userStream => _users.stream;
  User? get user => _users.value;

  Future<bool> login(String email, String password) async {
    final userId = await _userRepository.loginUser(
      email: email,
      password: password,
    );
    return userId != null && await _loadUser(userId);
  }

  Future<bool> register(String email, String password, String pseudo) async {
    final userId = await _userRepository.registerUser(
      email: email,
      password: password,
    );
    if (userId == null) return false;
    await _userRepository.createUserData(User(id: userId, pseudo: pseudo));
    return _loadUser(userId);
  }

  Future<bool> logout() async {
    try {
      _stopFollowing();
      await _userRepository.logout();
      _users.add(null);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _loadUser(String userId) async {
    final user = await _userRepository.getUserData(userId);
    if (user == null) {
      await logout();
      return false;
    }
    _users.add(user);
    _stopFollowing();
    _userSubscription = _userRepository
        .getUserDataStream(userId)
        // Base injoignable : on garde le dernier utilisateur connu.
        .listen(_users.add, onError: (_) {});
    return true;
  }

  // Sans attendre : la fin de l'abonnement ne doit pas bloquer l'écran.
  void _stopFollowing() {
    unawaited(_userSubscription?.cancel());
    _userSubscription = null;
  }
}
