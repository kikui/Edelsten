import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/correction.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/models/stone_field.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:edelsten/core/services/online_connection.dart';

typedef _Json = Map<String, dynamic>;

/// Les corrections partagées en ligne. Comme pour les ressentis,
/// `firebase/firestore.rules` décrit les documents et refuse toute écriture que
/// ce dépôt ne ferait pas : changer l'un oblige à changer l'autre.
///
/// Une fiche coûte au plus [shown] lectures, plus mon avis et les miennes que
/// la liste n'a pas ; une seule si personne n'a rien proposé et moi non plus.
/// [getMine] : une par pierre où j'ai un avis, plus une par correction proposée
/// ou approuvée. [getPending] : 20 au plus, puis rien pendant [pendingKept], et
/// 20 au plus chaque fois qu'on demande les plus anciennes. [getAdoptedNames] :
/// une par nom approuvé, [maxNames] au plus (une s'il n'y en a aucun), puis rien
/// pendant [namesKept].
class FirebaseCorrectionRepository implements CorrectionRepository {
  FirebaseCorrectionRepository(this._connection, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const int shown = 30;

  /// L'accueil s'ouvre et se rouvre sans cesse : il ne relit pas à chaque fois.
  static const Duration pendingKept = Duration(minutes: 10);

  /// Les noms changent peu, et chaque recherche les demande.
  static const Duration namesKept = Duration(hours: 1);
  static const int maxNames = 100;

  /// Jamais le cache : hors ligne, il répondrait « aucune correction ».
  static const GetOptions _online = GetOptions(source: Source.server);

  final OnlineConnection _connection;
  final DateTime Function() _now;

  _Pending? _pending;

  /// Lus ou en cours de lecture, depuis [_namesRead].
  Future<List<Correction>>? _names;
  late DateTime _namesRead;

  /// Ce que je viens de signaler : ne sert plus à chercher.
  final Set<String> _reported = {};

  /// Ce que je viens d'approuver ou de signaler : n'attend plus, même dans une
  /// lecture commencée avant.
  final Set<String> _treated = {};

  /// Compte mes approbations retirées : ce qui a été lu avant est à relire.
  int _withdrawals = 0;

  @override
  bool get isSample => false;

  @override
  Future<List<Correction>> getCorrections(String stoneId) async {
    return _connection.ask((firestore, auth) async {
      final uid = auth.currentUser?.uid;
      final corrections = _corrections(firestore, stoneId);
      final (list, review) = await (
        // Les règles refusent une liste qui pourrait en contenir une masquée. Ce
        // filtre et ces tris ont leur index dans firestore.indexes.json.
        corrections
            .where('hidden', isEqualTo: false)
            .orderBy('approvals', descending: true)
            .orderBy('date', descending: true)
            .limit(shown)
            .get(_online),
        uid == null
            ? Future.value(const _Review())
            : _reviewRef(
                firestore,
                stoneId,
                uid,
              ).get(_online).then((snapshot) => _Review.of(snapshot.data())),
      ).wait;
      final found = {
        for (final snapshot in list.docs)
          if (!review.reported.contains(snapshot.id))
            snapshot.id: snapshot.data(),
      };
      await Future.wait([
        for (final id in review.mine.values)
          if (!found.containsKey(id))
            corrections.doc(id).get(_online).then((snapshot) {
              if (snapshot.data() case final data?) found[id] = data;
            }),
      ]);
      return [
        for (final MapEntry(key: id, value: data) in found.entries)
          ?_fromMap(stoneId, id, data, review),
      ];
    });
  }

  @override
  Future<List<Correction>> getMine() async {
    return _connection.ask((firestore, auth) async {
      final uid = auth.currentUser?.uid;
      if (uid == null) return const [];
      // Les règles refusent la liste sans ce filtre, qui a son index dans
      // firestore.indexes.json.
      final reviews = await firestore
          .collectionGroup('reviews')
          .where('uid', isEqualTo: uid)
          .get(_online);
      final found = await Future.wait([
        for (final snapshot in reviews.docs)
          _reviewed(
            firestore,
            snapshot.reference.parent.parent!.id,
            _Review.of(snapshot.data()),
          ),
      ]);
      return [for (final corrections in found) ...corrections];
    });
  }

  @override
  Future<List<Correction>> getAdoptedNames() async {
    final kept = _names;
    final reading = kept != null && _now().difference(_namesRead) < namesKept
        ? kept
        : (_names = _readNames());
    _namesRead = reading == kept ? _namesRead : _now();
    try {
      return [
        for (final name in await reading)
          if (!_reported.contains(name.id)) name,
      ];
    } catch (_) {
      // À redemander : une panne ne se garde pas.
      if (identical(_names, reading)) _names = null;
      rethrow;
    }
  }

  Future<List<Correction>> _readNames() => _connection.ask((
    firestore,
    _,
  ) async {
    // La règle de cette liste, et son index dans firestore.indexes.json, sur
    // tout le groupe.
    final list = await firestore
        .collectionGroup('corrections')
        .where('hidden', isEqualTo: false)
        .where('field', isEqualTo: StoneField.otherNames.name)
        .where('approvals', isGreaterThanOrEqualTo: Correction.minApprovals)
        .orderBy('approvals', descending: true)
        .limit(maxNames)
        .get(_online);
    return [
      for (final snapshot in list.docs)
        ?_fromMap(
          snapshot.reference.parent.parent!.id,
          snapshot.id,
          snapshot.data(),
          const _Review(),
        ),
    ];
  });

  @override
  Future<PendingList> getPending({bool older = false}) async {
    final kept = _pending;
    if (older && kept != null) {
      // Même périmée : l'écran montre ce qu'elle contient, la suite s'y ajoute.
      if (kept.more) {
        await _readPending(kept);
        kept.readAt = _now();
      }
      return _pendingList(kept);
    }
    if (kept != null &&
        kept.withdrawals == _withdrawals &&
        _now().difference(kept.readAt) < pendingKept) {
      return _pendingList(kept);
    }
    final pending = _Pending(_withdrawals);
    await _readPending(pending);
    pending.readAt = _now();
    _pending = pending;
    return _pendingList(pending);
  }

  PendingList _pendingList(_Pending pending) => (
    corrections: [
      for (final correction in pending.corrections)
        if (!_treated.contains(correction.id)) correction,
    ],
    more: pending.more,
  );

  /// Ajoute à [pending] les propositions qui suivent celles qu'il a déjà. Un
  /// échec n'y change rien.
  Future<void> _readPending(_Pending pending) => _connection.ask((
    firestore,
    auth,
  ) async {
    final uid = auth.currentUser?.uid;
    // Les règles refusent la liste sans ce filtre sur `hidden` ni cette
    // limite. Son index, sur tout le groupe, est dans
    // firestore.indexes.json ; la suite d'une liste se sert du même.
    final query = firestore
        .collectionGroup('corrections')
        .where('hidden', isEqualTo: false)
        .where(
          'approvals',
          whereIn: [for (var i = 0; i < Correction.minApprovals; i++) i],
        )
        .orderBy('date', descending: true);
    final last = pending.last;
    // Après le document, pas après sa date : deux peuvent avoir la même.
    final page = last == null ? query : query.startAfterDocument(last);
    final list = await page.limit(CorrectionRepository.maxPending).get(_online);
    String stoneOf(DocumentSnapshot<_Json> snapshot) =>
        snapshot.reference.parent.parent!.id;
    final reviews = pending.reviews;
    if (uid != null) {
      // Mon avis sur une pierre déjà rencontrée n'est pas relu : ce que j'ai
      // fait depuis est dans [_treated].
      final stoneIds = {for (final snapshot in list.docs) stoneOf(snapshot)}
        ..removeWhere(reviews.containsKey);
      reviews.addEntries(
        await Future.wait([
          for (final stoneId in stoneIds)
            _reviewRef(firestore, stoneId, uid)
                .get(_online)
                .then(
                  (snapshot) => MapEntry(stoneId, _Review.of(snapshot.data())),
                ),
        ]),
      );
    }
    for (final snapshot in list.docs) {
      final stoneId = stoneOf(snapshot);
      final review = reviews[stoneId] ?? const _Review();
      final correction = _fromMap(
        stoneId,
        snapshot.id,
        snapshot.data(),
        review,
      );
      if (correction != null &&
          !correction.mine &&
          !correction.approved &&
          !review.reported.contains(correction.id)) {
        pending.corrections.add(correction);
      }
    }
    pending.last = list.docs.lastOrNull ?? last;
    pending.more = list.docs.length == CorrectionRepository.maxPending;
  });

  /// Les corrections que j'ai proposées et approuvées sur une pierre.
  static Future<List<Correction>> _reviewed(
    FirebaseFirestore firestore,
    String stoneId,
    _Review review,
  ) async {
    Future<Correction?> read(String id) async {
      final ref = _corrections(firestore, stoneId).doc(id);
      final data = (await ref.get(_online)).data();
      return data == null ? null : _fromMap(stoneId, id, data, review);
    }

    Future<Correction> readApproved(String id) async {
      final gone = Correction.gone(id: id, stoneId: stoneId);
      if (review.reported.contains(id)) return gone;
      final correction = await read(id);
      return correction == null || correction.hidden ? gone : correction;
    }

    final corrections = await Future.wait([
      for (final id in review.mine.values) read(id),
      for (final id in review.approved) readApproved(id),
    ]);
    return [...corrections.nonNulls];
  }

  @override
  Future<Correction> propose({
    required String stoneId,
    required StoneField field,
    required String value,
    required String source,
    required String author,
    String license = '',
  }) async {
    return _connection.ask((firestore, _) async {
      final uid = await _connection.signIn();
      final ref = _corrections(firestore, stoneId).doc();
      await firestore.runTransaction((transaction) async {
        final reviewRef = _reviewRef(firestore, stoneId, uid);
        final review = _Review.of((await transaction.get(reviewRef)).data());
        if (review.mine.containsKey(field.name)) {
          throw StateError('Déjà proposée.');
        }
        transaction.set(ref, {
          'field': field.name,
          'value': value,
          'source': source,
          if (field == StoneField.picture) 'license': license,
          'author': author,
          'date': FieldValue.serverTimestamp(),
          'approvals': 0,
          'reports': 0,
          'hidden': false,
        });
        review.save(
          transaction,
          reviewRef,
          ref.id,
          mine: {...review.mine, field.name: ref.id},
        );
      });
      return Correction(
        id: ref.id,
        stoneId: stoneId,
        field: field,
        value: value,
        source: source,
        license: license,
        author: author,
        date: DateTime.now(),
        mine: true,
      );
    });
  }

  @override
  Future<void> delete(Correction correction) async {
    await _review(correction, (transaction, review, ref, reviewRef) async {
      if (review.mine[correction.field.name] != correction.id) {
        // Déjà supprimée, d'un autre onglet.
        if (correction.mine) return;
        throw StateError('Cette correction est à quelqu\'un d\'autre.');
      }
      transaction.delete(ref);
      review.save(
        transaction,
        reviewRef,
        correction.id,
        mine: {...review.mine}..remove(correction.field.name),
      );
    });
    _forgetNames(correction);
  }

  /// Après ce que j'ai changé à un nom : la prochaine recherche le relira.
  void _forgetNames(Correction correction) {
    if (correction.field == StoneField.otherNames) _names = null;
  }

  @override
  Future<void> setApproval(
    Correction correction, {
    required bool approved,
  }) async {
    // Levée dans la transaction, l'exception ne ressortirait pas telle quelle sur
    // le web.
    var gone = false;
    await _review(correction, (transaction, review, ref, reviewRef) async {
      final id = correction.id;
      if (review.mine.containsValue(id)) {
        throw StateError('On n\'approuve pas la sienne.');
      }
      if (review.approved.contains(id) == approved) return;
      // On peut retirer son approbation d'une correction disparue, pas l'y
      // ajouter.
      final data = approved
          ? await readShown(transaction, ref)
          : (await transaction.get(ref)).data();
      gone = data == null && approved;
      if (gone) return;
      if (data != null) {
        transaction.update(ref, {
          'approvals': FieldValue.increment(approved ? 1 : -1),
        });
      }
      review.save(
        transaction,
        reviewRef,
        id,
        approved: [
          for (final other in review.approved)
            if (other != id) other,
          if (approved) id,
        ],
      );
    });
    if (approved) {
      _treated.add(correction.id);
    } else {
      // Elle attend de nouveau : à relire.
      _treated.remove(correction.id);
      _withdrawals++;
    }
    _forgetNames(correction);
    if (gone) throw const GoneException();
  }

  @override
  Future<void> report(Correction correction) async {
    await _review(correction, (transaction, review, ref, reviewRef) async {
      final id = correction.id;
      if (review.mine.containsValue(id)) {
        throw StateError('On ne signale pas la sienne.');
      }
      if (review.reported.contains(id)) return;
      final data = await readShown(transaction, ref);
      if (data == null) return;
      final reports = (data['reports'] as int) + 1;
      transaction.update(ref, {
        'reports': reports,
        'hidden': reports >= Feeling.maxReports,
      });
      review.save(
        transaction,
        reviewRef,
        id,
        reported: [...review.reported, id],
      );
    });
    _treated.add(correction.id);
    _reported.add(correction.id);
  }

  /// Une transaction sur une correction, après avoir relu mon avis.
  Future<void> _review(
    Correction correction,
    Future<void> Function(
      Transaction transaction,
      _Review review,
      DocumentReference<_Json> ref,
      DocumentReference<_Json> reviewRef,
    )
    change,
  ) async {
    return _connection.ask((firestore, _) async {
      final uid = await _connection.signIn();
      final reviewRef = _reviewRef(firestore, correction.stoneId, uid);
      await retryRefused(
        () => firestore.runTransaction((transaction) async {
          final review = _Review.of((await transaction.get(reviewRef)).data());
          await change(
            transaction,
            review,
            _corrections(firestore, correction.stoneId).doc(correction.id),
            reviewRef,
          );
        }),
      );
    });
  }

  static CollectionReference<_Json> _corrections(
    FirebaseFirestore firestore,
    String stoneId,
  ) => firestore.collection('stones/$stoneId/corrections');

  static DocumentReference<_Json> _reviewRef(
    FirebaseFirestore firestore,
    String stoneId,
    String uid,
  ) => firestore.doc('stones/$stoneId/reviews/$uid');

  /// Null si cette version de l'appli ne connaît pas la donnée corrigée.
  static Correction? _fromMap(
    String stoneId,
    String id,
    _Json data,
    _Review review,
  ) {
    final field = StoneField.values.asNameMap()[data['field']];
    if (field == null) return null;
    return Correction(
      id: id,
      stoneId: stoneId,
      field: field,
      value: data['value'] as String,
      source: data['source'] as String,
      license: data['license'] as String? ?? '',
      author: data['author'] as String,
      date: (data['date'] as Timestamp).toDate(),
      approvals: data['approvals'] as int,
      approved: review.approved.contains(id),
      mine: review.mine.containsValue(id),
      hidden: data['hidden'] as bool,
    );
  }
}

/// Les propositions à approuver déjà lues, et de quoi lire la suite.
class _Pending {
  _Pending(this.withdrawals);

  /// Combien d'approbations j'avais retirées en commençant.
  final int withdrawals;
  final List<Correction> corrections = [];

  /// Mon avis sur chaque pierre rencontrée.
  final Map<String, _Review> reviews = {};
  late DateTime readAt;
  DocumentSnapshot<_Json>? last;
  bool more = false;
}

/// Mon avis sur les corrections d'une pierre : celles que j'ai proposées,
/// approuvées et signalées.
class _Review {
  const _Review({
    this.mine = const {},
    this.approved = const [],
    this.reported = const [],
  });

  factory _Review.of(_Json? data) => _Review(
    mine: {...?(data?['mine'] as Map?)?.cast<String, String>()},
    approved: [...?(data?['approved'] as List?)?.cast<String>()],
    reported: [...?(data?['reported'] as List?)?.cast<String>()],
  );

  /// Donnée corrigée → ma correction.
  final Map<String, String> mine;
  final List<String> approved;
  final List<String> reported;

  /// Enregistre ce qui change ; [last], la correction touchée, dit aux règles
  /// laquelle vérifier.
  void save(
    Transaction transaction,
    DocumentReference<_Json> ref,
    String last, {
    Map<String, String>? mine,
    List<String>? approved,
    List<String>? reported,
  }) => transaction.set(ref, {
    // Répété du chemin, pour que getMine retrouve mes avis sur toutes les
    // pierres.
    'uid': ref.id,
    'mine': mine ?? this.mine,
    'approved': approved ?? this.approved,
    'reported': reported ?? this.reported,
    'last': last,
  });
}
