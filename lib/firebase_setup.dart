import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
const _appId = String.fromEnvironment('FIREBASE_APP_ID');
const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

/// Démarre Firebase si la configuration est donnée à la compilation
/// (`--dart-define=FIREBASE_API_KEY=…`). Sans elle, l'appli démarre quand même
/// et les écrans qui lisent la base affichent un message d'erreur.
Future<void> setupFirebase() async {
  if (_apiKey.isEmpty || _projectId.isEmpty) return;
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: _apiKey,
        appId: _appId,
        messagingSenderId: _senderId,
        projectId: _projectId,
      ),
    );
  } catch (error) {
    debugPrint('Firebase indisponible : $error');
  }
}
