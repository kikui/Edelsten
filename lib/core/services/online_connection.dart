import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Lit [ref] dans une transaction. Null s'il est supprimé, ou masqué depuis que
/// je l'ai vu : les règles ne me le montrent alors plus.
Future<Map<String, dynamic>?> readShown(
  Transaction transaction,
  DocumentReference<Map<String, dynamic>> ref,
) async {
  try {
    final data = (await transaction.get(ref)).data();
    return data?['hidden'] == true ? null : data;
  } on FirebaseException catch (error) {
    if (error.code == 'permission-denied') return null;
    rethrow;
  }
}

/// Lance une transaction, et la recommence si les règles la refusent. Elles
/// jugent l'état du moment, elle partait de ce qu'elle a lu : si quelqu'un a
/// signalé ou supprimé le même texte entre les deux, elle est refusée, et
/// Firestore ne réessaie pas un refus. Relire suffit alors. Un même texte ne peut
/// être signalé que [Feeling.maxReports] fois avant d'être masqué : pas besoin de
/// plus d'essais.
Future<void> retryRefused(Future<void> Function() transaction) async {
  for (var left = Feeling.maxReports; ; left--) {
    try {
      return await transaction();
    } on FirebaseException catch (error) {
      final refused = const {
        'permission-denied',
        'not-found',
      }.contains(error.code);
      if (!refused || left == 0) rethrow;
    }
  }
}

typedef OnlineServices = ({FirebaseFirestore firestore, FirebaseAuth auth});

/// La connexion à Firebase et mon compte anonyme. Une seule pour tous les
/// dépôts en ligne : chacun la sienne créerait deux comptes.
class OnlineConnection {
  OnlineConnection(this._connect, {NetworkStatus? network})
    : _network = network ?? NetworkStatus();

  final Future<OnlineServices> Function() _connect;
  final NetworkStatus _network;
  Future<OnlineServices>? _connecting;
  Future<String>? _signingIn;

  /// Une seule connexion ; ratée, elle sera réessayée. Sans réseau, échoue tout
  /// de suite : Firebase, lui, essaierait longtemps.
  Future<OnlineServices> services() async {
    if (_network.offline) throw const OfflineException();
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
