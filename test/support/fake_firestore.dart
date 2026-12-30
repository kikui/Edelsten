import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/stone_trends.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Une base en mémoire dont les transactions écrivent tout ou rien. Celles du
/// paquet écrivent au fur et à mesure et ignorent `SetOptions(merge: true)`.
class MemoryFirestore extends FakeFirebaseFirestore {
  /// Vrai : une transaction ne peut pas lire un ressenti masqué, comme avec les
  /// règles pour qui ne l'a ni écrit ni voté.
  bool deniesHidden = false;

  /// Ce que d'autres écrivent juste avant mes prochaines transactions, que les
  /// règles refusent alors : elles partaient d'un compte dépassé.
  final List<Future<void> Function()> overtakers = [];

  /// Vrai : lire marche, enregistrer est refusé par [refusal].
  bool writesRefused = false;
  String refusal = 'resource-exhausted';

  /// Vrai : une liste se lit encore, un document seul non.
  bool documentsFail = false;

  @override
  DocumentReference<Map<String, dynamic>> doc(String path) =>
      documentsFail ? throw StateError('en panne') : super.doc(path);

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    final writes = batch();
    final T result;
    try {
      result = await transactionHandler(_Transaction(writes, deniesHidden));
    } on GoneException {
      // Sur le web, elle ressort sous un autre type : personne ne la reconnaît.
      throw StateError('À lever après la transaction.');
    }
    if (overtakers.isNotEmpty) {
      await overtakers.removeAt(0)();
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      );
    }
    if (writesRefused) {
      throw FirebaseException(plugin: 'cloud_firestore', code: refusal);
    }
    await writes.commit();
    return result;
  }
}

class _Transaction implements Transaction {
  _Transaction(this._writes, this._deniesHidden);

  final WriteBatch _writes;
  final bool _deniesHidden;
  bool _written = false;

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> documentReference,
  ) async {
    // Firestore le refuse aussi.
    if (_written) throw StateError('Lecture après une écriture.');
    final snapshot = await documentReference.get();
    final data = snapshot.data();
    if (_deniesHidden && data is Map && data['hidden'] == true) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      );
    }
    return snapshot;
  }

  @override
  Transaction delete(DocumentReference documentReference) {
    _written = true;
    _writes.delete(documentReference);
    return this;
  }

  @override
  Transaction update(
    DocumentReference documentReference,
    Map<Object, Object?> data,
  ) {
    _written = true;
    _writes.update(documentReference, data.cast<String, dynamic>());
    return this;
  }

  @override
  Transaction set<T>(
    DocumentReference<T> documentReference,
    T data, [
    SetOptions? options,
  ]) {
    _written = true;
    _writes.set(documentReference, data, options);
    return this;
  }
}

/// Une connexion qui compte les lectures des tendances, reconnues à leur type.
class CountingConnection extends OnlineConnection {
  CountingConnection(super.connect);

  int trendsRead = 0;

  /// Attendu avant de rendre chaque réponse, déjà lue.
  Future<void> Function()? delay;

  @override
  Future<T> ask<T>(
    Future<T> Function(FirebaseFirestore firestore, FirebaseAuth auth) request,
  ) {
    if (T == Map<String, StoneTrends>) trendsRead++;
    return super.ask((firestore, auth) async {
      final answer = await request(firestore, auth);
      await delay?.call();
      return answer;
    });
  }
}
