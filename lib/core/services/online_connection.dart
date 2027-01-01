import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/services/daily_quota.dart';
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
  OnlineConnection(
    this._connect, {
    NetworkStatus? network,
    DailyQuota? quota,
    Future<bool> Function()? readsExhausted,
    this._readDirectly,
  }) : _network = network ?? NetworkStatus(),
       _quota = quota ?? DailyQuota(),
       _readsExhausted = readsExhausted ?? (() async => false);

  final Future<OnlineServices> Function() _connect;
  final NetworkStatus _network;
  final DailyQuota _quota;

  /// Demande à Firestore, sans passer par son SDK, si l'offre est épuisée.
  final Future<bool> Function() _readsExhausted;

  /// Lit un document public sans le SDK. Lève [QuotaException] si l'offre est
  /// épuisée. Null : toujours par le SDK.
  final Future<Map<String, dynamic>?> Function(String path)? _readDirectly;
  Future<OnlineServices>? _connecting;
  Future<String>? _signingIn;

  /// Toute demande à la communauté passe par ici : un refus faute d'offre se
  /// retient dans [DailyQuota], que les écrans lisent pour dire pourquoi.
  Future<T> ask<T>(
    Future<T> Function(FirebaseFirestore firestore, FirebaseAuth auth) request,
  ) async {
    try {
      final (:firestore, :auth) = await _services();
      // Déjà épuisée : le savoir tout de suite, sans les essais du SDK, qui
      // durent plusieurs secondes.
      if (_quota.backAt != null && await _readsExhausted()) {
        throw const QuotaException();
      }
      final answer = await request(firestore, auth);
      _quota.clear();
      return answer;
    } catch (error) {
      await _isExhausted(error) ? _quota.exhaust() : _quota.clear();
      rethrow;
    }
  }

  /// Un document que tout le monde peut lire, ou null s'il n'existe pas. Sans
  /// attendre le SDK, qui met plusieurs secondes à démarrer sur un téléphone
  /// modeste (`firebase/essai.ouverture.js`) ; par lui si cela échoue.
  Future<Map<String, dynamic>?> read(String path) async {
    final readDirectly = _readDirectly;
    if (readDirectly != null && !_network.offline) {
      try {
        final data = await readDirectly(path);
        _quota.clear();
        // Prêt pour la suite : une fiche, un vote.
        _services().ignore();
        return data;
      } on QuotaException {
        _quota.exhaust();
        rethrow;
      } catch (_) {}
    }
    return ask(
      // Jamais le cache : hors ligne, il répondrait que rien n'existe.
      (firestore, _) async =>
          (await firestore
                  .doc(path)
                  .get(const GetOptions(source: Source.server)))
              .data(),
    );
  }

  Future<bool> _isExhausted(Object error) async => switch (error) {
    QuotaException() || FirebaseException(code: 'resource-exhausted') => true,
    OfflineException() ||
    GoneException() ||
    FirebaseException(code: 'permission-denied' || 'not-found') => false,
    // Une lecture refusée ressort du SDK comme une panne de réseau, et dans une
    // transaction, sur le web, sans son code.
    _ => await _readsExhausted(),
  };

  /// Une seule connexion ; ratée, elle sera réessayée. Sans réseau, échoue tout
  /// de suite : Firebase, lui, essaierait longtemps.
  Future<OnlineServices> _services() async {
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
    final (firestore: _, :auth) = await _services();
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
