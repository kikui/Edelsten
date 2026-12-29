import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

/// Une base en mémoire dont les transactions écrivent tout ou rien. Celles du
/// paquet écrivent au fur et à mesure et ignorent `SetOptions(merge: true)`.
class MemoryFirestore extends FakeFirebaseFirestore {
  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    final writes = batch();
    final result = await transactionHandler(_Transaction(writes));
    await writes.commit();
    return result;
  }
}

class _Transaction implements Transaction {
  _Transaction(this._writes);

  final WriteBatch _writes;
  bool _written = false;

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> documentReference,
  ) {
    // Firestore le refuse aussi.
    if (_written) throw StateError('Lecture après une écriture.');
    return documentReference.get();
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
