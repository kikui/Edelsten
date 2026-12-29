import 'package:edelsten/core/services/authentication_service.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/widgets.dart';

class LoginModel extends BaseModel {
  final AuthenticationService _authenticationService =
      locator<AuthenticationService>();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  String errorMessage = '';

  Future<bool> login() async {
    final email = emailController.text.trim();
    final password = passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      errorMessage = 'Identification invalide !';
      return false;
    }
    setState(ViewState.busy);
    var success = false;
    errorMessage = 'Aucun compte trouvé pour cette adresse mail.';
    try {
      success = await _authenticationService.login(email, password);
    } on FirebaseException catch (error) {
      errorMessage = convertErrorMessage(error.code);
    } catch (_) {
      errorMessage = convertErrorMessage('');
    }
    setState(ViewState.idle);
    return success;
  }

  static String convertErrorMessage(String code) => switch (code) {
    'invalid-email' => "L'adresse mail n'est pas valide !",
    'wrong-password' ||
    'user-not-found' ||
    'invalid-credential' => "L'adresse mail ou le mot de passe est faux !",
    _ => 'Erreur de connexion avec la base de données !',
  };

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }
}
