import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Les valeurs du projet Firebase, données à la compilation
/// (`--dart-define-from-file=firebase/config.json`), jamais dans le dépôt.
const Map<String, String> _config = {
  'FIREBASE_API_KEY': String.fromEnvironment('FIREBASE_API_KEY'),
  'FIREBASE_APP_ID': String.fromEnvironment('FIREBASE_APP_ID'),
  'FIREBASE_SENDER_ID': String.fromEnvironment('FIREBASE_SENDER_ID'),
  'FIREBASE_PROJECT_ID': String.fromEnvironment('FIREBASE_PROJECT_ID'),
};
const String _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

/// Pour essayer l'appli sur les émulateurs : leur adresse, sans le port.
const String _emulators = String.fromEnvironment('FIREBASE_EMULATORS');

/// La communauté en ligne, ou null sans configuration : l'appli garde alors
/// celle d'exemple. Rien n'est contacté avant la première lecture.
OnlineConnection? onlineConnection({
  NetworkStatus? network,
  Map<String, String> config = _config,
}) {
  final missing = [
    for (final MapEntry(:key, :value) in config.entries)
      if (value.isEmpty) key,
  ];
  if (missing.length == config.length) return null;
  // Une erreur de compilation : la taire ferait passer l'exemple pour vrai.
  if (missing.isNotEmpty) {
    throw StateError('Configuration Firebase incomplète : $missing');
  }
  return OnlineConnection(() => _connect(config), network: network);
}

Future<OnlineServices> _connect(Map<String, String> config) async {
  // Déjà là si une connexion précédente a échoué après cette étape.
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: config['FIREBASE_API_KEY']!,
        appId: config['FIREBASE_APP_ID']!,
        messagingSenderId: config['FIREBASE_SENDER_ID']!,
        projectId: config['FIREBASE_PROJECT_ID']!,
        authDomain: _authDomain.isEmpty ? null : _authDomain,
      ),
    );
    if (_emulators.isNotEmpty) {
      FirebaseFirestore.instance.useFirestoreEmulator(_emulators, 8085);
      await FirebaseAuth.instance.useAuthEmulator(_emulators, 9099);
    }
  }
  return (firestore: FirebaseFirestore.instance, auth: FirebaseAuth.instance);
}
