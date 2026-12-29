import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

typedef OnlineServices = ({FirebaseFirestore firestore, FirebaseAuth auth});

/// La connexion à Firebase et mon compte anonyme. Une seule pour tous les
/// dépôts en ligne : chacun la sienne créerait deux comptes.
class OnlineConnection {
  OnlineConnection(this._connect);

  final Future<OnlineServices> Function() _connect;
  Future<OnlineServices>? _connecting;
  Future<String>? _signingIn;

  /// Une seule connexion ; ratée, elle sera réessayée.
  Future<OnlineServices> services() async {
    final connecting = _connecting ??= _connect();
    try {
      return await connecting;
    } catch (_) {
      if (identical(_connecting, connecting)) _connecting = null;
      rethrow;
    }
  }

  /// Mon compte anonyme, créé la première fois que j'écris ou que je vote :
  /// lire n'en demande pas.
  Future<String> signIn() async {
    final (firestore: _, :auth) = await services();
    if (auth.currentUser case final user?) return user.uid;
    // Deux votes rapprochés ne doivent pas créer deux comptes.
    final signingIn = _signingIn ??= auth.signInAnonymously().then(
      (credential) => credential.user!.uid,
    );
    try {
      return await signingIn;
    } finally {
      if (identical(_signingIn, signingIn)) _signingIn = null;
    }
  }
}
