import 'package:edelsten/core/services/authentication_service.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter/widgets.dart';

class RegisterModel extends BaseModel {
  final AuthenticationService _authenticationService =
      locator<AuthenticationService>();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController passwordCheckerController =
      TextEditingController();
  String errorMessage = '';

  Future<bool> register() async {
    final email = emailController.text.trim();
    final username = usernameController.text.trim();
    final password = passwordController.text;
    final passwordChecker = passwordCheckerController.text;

    final problem = _check(email, username, password, passwordChecker);
    if (problem != null) {
      errorMessage = problem;
      return false;
    }
    setState(ViewState.busy);
    var success = false;
    errorMessage = 'Une erreur est survenue, merci de réessayer.';
    try {
      success = await _authenticationService.register(
        email,
        password,
        username,
      );
    } catch (_) {
      errorMessage = 'Erreur de connexion avec la base de données !';
    }
    setState(ViewState.idle);
    return success;
  }

  String? _check(
    String email,
    String username,
    String password,
    String passwordChecker,
  ) {
    if ([email, username, password, passwordChecker].any((t) => t.isEmpty)) {
      return 'Merci de ne pas laisser de champs vides.';
    }
    if (password != passwordChecker) {
      return 'Les mots de passe ne correspondent pas.';
    }
    if (password.length < 6) {
      return 'Le mot de passe doit faire au moins 6 caractères.';
    }
    return null;
  }

  @override
  void dispose() {
    emailController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    passwordCheckerController.dispose();
    super.dispose();
  }
}
