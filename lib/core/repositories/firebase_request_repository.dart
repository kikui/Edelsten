import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/models/stone_request.dart';
import 'package:edelsten/core/repositories/request_repository.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _Json = Map<String, dynamic>;

/// Les demandes partagées en ligne. Comme pour les ressentis,
/// `firebase/firestore.rules` décrit les documents et refuse toute écriture que
/// ce dépôt ne ferait pas : changer l'un oblige à changer l'autre.
///
/// L'écran coûte au plus [RequestRepository.shown] lectures, plus mes soutiens
/// (un document) et mes demandes que la liste n'a pas, donc 31. [getMine] : 11.
class FirebaseRequestRepository implements RequestRepository {
  FirebaseRequestRepository(this._connection);

  /// Jamais le cache : hors ligne, il répondrait « aucune demande ».
  static const GetOptions _online = GetOptions(source: Source.server);

  /// Mes soutiens, recopiés sur l'appareil chaque fois qu'ils sont lus ou
  /// changés : l'accueil les connaît ainsi sans rien lire.
  static const String askedKey = 'askedStones';

  final OnlineConnection _connection;
  late final SharedPreferencesAsync _store = SharedPreferencesAsync();

  @override
  bool get isSample => false;

  @override
  Future<List<StoneRequest>> getRequests() => _connection.ask((
    firestore,
    auth,
  ) async {
    final uid = auth.currentUser?.uid;
    final (list, support) = await (
      // Les règles refusent la liste sans ce filtre ni cette limite. Son index
      // est dans firestore.indexes.json.
      firestore
          .collection('requests')
          .where('hidden', isEqualTo: false)
          .orderBy('supports', descending: true)
          .orderBy('date', descending: true)
          .limit(RequestRepository.shown)
          .get(_online),
      uid == null
          ? Future.value(const _Support())
          : _readMySupport(firestore, uid),
    ).wait;
    final found = {
      for (final snapshot in list.docs)
        if (!support.reported.contains(snapshot.id))
          snapshot.id: _fromMap(snapshot.data(), support, snapshot.id),
    };
    return [
      ...found.values,
      ...await _readAll(firestore, support, [
        for (final id in support.supported)
          if (!found.containsKey(id)) id,
      ]),
    ];
  });

  @override
  Future<List<StoneRequest>> getMine() =>
      _connection.ask((firestore, auth) async {
        final uid = auth.currentUser?.uid;
        if (uid == null) return const [];
        final support = await _readMySupport(firestore, uid);
        return _readAll(firestore, support, support.supported);
      });

  @override
  Future<Set<String>> getAsked() async => {
    ...?await _store.getStringList(askedKey),
  };

  Future<_Support> _readMySupport(
    FirebaseFirestore firestore,
    String uid,
  ) async {
    final support = _Support.of(
      (await _supportRef(firestore, uid).get(_online)).data(),
    );
    await _remember(support);
    return support;
  }

  /// Un appareil qui ne garde rien n'empêche pas de demander une pierre.
  Future<void> _remember(_Support support) async {
    try {
      await _store.setStringList(askedKey, support.supported);
    } catch (_) {}
  }

  static Future<List<StoneRequest>> _readAll(
    FirebaseFirestore firestore,
    _Support support,
    List<String> ids,
  ) => Future.wait([
    for (final id in ids)
      _requestRef(
        firestore,
        id,
      ).get(_online).then((snapshot) => _fromMap(snapshot.data(), support, id)),
  ]);

  @override
  Future<StoneRequest> support(String name) async {
    final id = StoneRequest.idOf(name);
    StoneRequest? found;
    await _change(id, (transaction, support, ref, supportRef) async {
      // Repart de zéro à chaque essai.
      found = null;
      if (support.reported.contains(id)) return support;
      final already = support.supported.contains(id);
      if (!already && support.supported.length >= StoneRequest.maxSupported) {
        throw StateError('Trop de demandes.');
      }
      final _Json? data;
      try {
        data = (await transaction.get(ref)).data();
      } on FirebaseException catch (error) {
        // Masquée : les règles ne me la montrent pas.
        if (error.code == 'permission-denied') return support;
        rethrow;
      }
      if (already) {
        found = _fromMap(data, support, id);
        return support;
      }
      if (data?['hidden'] == true) return support;
      if (data == null) {
        transaction.set(ref, {
          'name': name,
          'date': FieldValue.serverTimestamp(),
          'supports': 1,
          'reports': 0,
          'hidden': false,
        });
        found = StoneRequest(name: name, date: DateTime.now(), supported: true);
      } else {
        transaction.update(ref, {'supports': FieldValue.increment(1)});
        found = _fromMap(data, support, id).withSupport(true);
      }
      return support.save(
        transaction,
        supportRef,
        id,
        supported: [...support.supported, id],
      );
    });
    // Levée dans la transaction, elle ne ressortirait pas telle quelle sur le
    // web.
    return found ?? (throw const GoneException());
  }

  @override
  Future<void> withdraw(StoneRequest request) =>
      _change(request.id, (transaction, support, ref, supportRef) async {
        // Déjà retiré, d'un autre onglet.
        if (!support.supported.contains(ref.id)) return support;
        final data = (await transaction.get(ref)).data();
        if (data != null) {
          // Masquée, elle reste : supprimée, on pourrait la publier de nouveau.
          if (data['supports'] == 1 && data['hidden'] == false) {
            transaction.delete(ref);
          } else {
            transaction.update(ref, {'supports': FieldValue.increment(-1)});
          }
        }
        return support.save(
          transaction,
          supportRef,
          ref.id,
          supported: [
            for (final other in support.supported)
              if (other != ref.id) other,
          ],
        );
      });

  @override
  Future<void> report(StoneRequest request) =>
      _change(request.id, (transaction, support, ref, supportRef) async {
        if (support.supported.contains(ref.id)) {
          throw StateError('Je la soutiens.');
        }
        if (support.reported.contains(ref.id)) return support;
        final data = await readShown(transaction, ref);
        if (data == null) return support;
        final reports = (data['reports'] as int) + 1;
        transaction.update(ref, {
          'reports': reports,
          'hidden': reports >= Feeling.maxReports,
        });
        return support.save(
          transaction,
          supportRef,
          ref.id,
          reported: [...support.reported, ref.id],
        );
      });

  /// Une transaction sur une demande, après avoir relu mes soutiens. [change]
  /// rend ce qu'ils deviennent.
  Future<void> _change(
    String id,
    Future<_Support> Function(
      Transaction transaction,
      _Support support,
      DocumentReference<_Json> ref,
      DocumentReference<_Json> supportRef,
    )
    change,
  ) => _connection.ask((firestore, _) async {
    final supportRef = _supportRef(firestore, await _connection.signIn());
    _Support? changed;
    await retryRefused(
      () => firestore.runTransaction((transaction) async {
        final support = _Support.of((await transaction.get(supportRef)).data());
        changed = await change(
          transaction,
          support,
          _requestRef(firestore, id),
          supportRef,
        );
      }),
    );
    if (changed case final changed?) await _remember(changed);
  });

  static DocumentReference<_Json> _requestRef(
    FirebaseFirestore firestore,
    String id,
  ) => firestore.doc('requests/$id');

  static DocumentReference<_Json> _supportRef(
    FirebaseFirestore firestore,
    String uid,
  ) => firestore.doc('supporters/$uid');

  /// [data] null : une demande que je soutiens, effacée à la main une fois la
  /// pierre au catalogue. Son identifiant suffit pour en retirer mon soutien.
  static StoneRequest _fromMap(_Json? data, _Support support, String id) {
    final supported = support.supported.contains(id);
    if (data == null) {
      return StoneRequest(
        name: StoneRequest.clean(id.replaceAll('-', ' ')),
        date: DateTime.fromMillisecondsSinceEpoch(0),
        supported: supported,
      );
    }
    return StoneRequest(
      name: data['name'] as String,
      date: (data['date'] as Timestamp).toDate(),
      supports: data['supports'] as int,
      supported: supported,
      hidden: data['hidden'] as bool,
    );
  }
}

/// Les demandes que je soutiens et celles que j'ai signalées.
class _Support {
  const _Support({this.supported = const [], this.reported = const []});

  factory _Support.of(_Json? data) => _Support(
    supported: [...?(data?['supported'] as List?)?.cast<String>()],
    reported: [...?(data?['reported'] as List?)?.cast<String>()],
  );

  final List<String> supported;
  final List<String> reported;

  /// Enregistre ce qui change ; [last], la demande touchée, dit aux règles
  /// laquelle vérifier. Rend ce qui est enregistré.
  _Support save(
    Transaction transaction,
    DocumentReference<_Json> ref,
    String last, {
    List<String>? supported,
    List<String>? reported,
  }) {
    final saved = _Support(
      supported: supported ?? this.supported,
      reported: reported ?? this.reported,
    );
    transaction.set(ref, {
      'supported': saved.supported,
      'reported': saved.reported,
      'last': last,
    });
    return saved;
  }
}
