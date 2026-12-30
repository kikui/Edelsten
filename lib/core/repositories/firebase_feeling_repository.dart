import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/chakra.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/models/feeling_word.dart';
import 'package:edelsten/core/models/stone_trends.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/services/online_connection.dart';

typedef _Json = Map<String, dynamic>;

/// Les ressentis partagés en ligne. Les documents sont décrits en tête de
/// `firebase/firestore.rules`, qui refuse toute écriture que ce dépôt ne ferait
/// pas : changer l'un oblige à changer l'autre.
///
/// L'offre gratuite compte chaque lecture : une seule pour les tendances de
/// toutes les pierres, puis rien pendant [trendsKept] ; pour une fiche, une par
/// ressenti plus ma voix, 32 au plus, puis 10 à chaque page demandée
/// ([getMore]) ; pour mes ressentis, une par pierre où j'ai une voix plus une par ressenti ; pour les
/// derniers écrits, 12 au plus (6, plus ma voix sur chaque pierre), puis rien
/// pendant [latestKept].
class FirebaseFeelingRepository implements FeelingRepository {
  FirebaseFeelingRepository(this._connection, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  /// L'accueil et chaque fiche les demandent : passer de l'un à l'autre ne les
  /// relit pas à chaque fois.
  static const Duration trendsKept = Duration(minutes: 1);

  /// L'accueil s'ouvre et se rouvre sans cesse : il ne relit pas à chaque fois.
  static const Duration latestKept = Duration(minutes: 10);

  /// Jamais le cache : hors ligne, il répondrait « aucun ressenti ».
  static const GetOptions _online = GetOptions(source: Source.server);

  final OnlineConnection _connection;
  final DateTime Function() _now;

  ({DateTime readAt, Map<String, StoneTrends> trends})? _trends;

  /// La lecture des tendances en cours, et [_changes] quand elle est partie.
  ({int changes, Future<Map<String, StoneTrends>> trends})? _readingTrends;

  ({DateTime readAt, List<Feeling> feelings})? _latest;

  /// Où j'en suis dans les ressentis de chaque pierre ouverte.
  final Map<String, _Reading> _readings = {};

  /// Change à chaque écriture : ce qui a été demandé avant est périmé.
  int _changes = 0;

  @override
  bool get isSample => false;

  @override
  Future<List<Feeling>> getFeelings(String stoneId) async {
    return _connection.ask((firestore, auth) async {
      final uid = auth.currentUser?.uid;
      final (voted, voice) = await (
        _first(
          firestore,
          stoneId,
          by: 'votes',
          limit: FeelingRepository.mostVoted,
        ),
        uid == null
            ? Future.value(const _Voice())
            : _voiceRef(
                firestore,
                stoneId,
                uid,
              ).get(_online).then((snapshot) => _Voice.of(snapshot.data())),
      ).wait;
      // Tous déjà lus, sauf sur les pierres les plus commentées : les relire par
      // date compterait double.
      final all = voted.docs.length < FeelingRepository.mostVoted;
      final recent = all
          ? null
          : await _first(
              firestore,
              stoneId,
              by: 'date',
              limit: FeelingRepository.mostRecent,
            );
      final found = {
        for (final snapshot in [...voted.docs, ...?recent?.docs])
          if (!voice.reported.contains(snapshot.id))
            snapshot.id: snapshot.data(),
      };
      final mine = voice.mine;
      if (mine != null && !found.containsKey(mine)) {
        final data = (await _feelings(
          firestore,
          stoneId,
        ).doc(mine).get(_online)).data();
        if (data != null) found[mine] = data;
      }
      _readings[stoneId] = _Reading(voice)
        ..seen.addAll([...found.keys, ...voice.reported])
        ..add(null, voted.docs, last: all);
      return [
        for (final MapEntry(key: id, value: data) in found.entries)
          ?_fromMap(stoneId, id, data, voice),
      ];
    });
  }

  @override
  bool mayHaveMore(String stoneId, {Enum? about}) =>
      _readings[stoneId]?.mayHaveMore(about) ?? false;

  /// Par votes, à la suite des plus votés déjà lus : ne s'y répètent que les
  /// derniers écrits et ce qu'un autre choix a déjà fait lire. Une page qui n'a
  /// rien d'autre ne montrerait rien : la suivante est lue aussitôt.
  @override
  Future<List<Feeling>> getMore(String stoneId, {Enum? about}) async {
    final reading = _readings[stoneId];
    if (reading == null) return const [];
    return _connection.ask((firestore, _) async {
      final more = <Feeling>[];
      while (more.isEmpty && reading.mayHaveMore(about)) {
        final found = (await _first(
          firestore,
          stoneId,
          by: 'votes',
          limit: FeelingRepository.page,
          about: about,
          after: reading.lastAbout(about),
        )).docs;
        reading.add(about, found, last: found.length < FeelingRepository.page);
        for (final snapshot in found) {
          if (!reading.seen.add(snapshot.id)) continue;
          final feeling = _fromMap(
            stoneId,
            snapshot.id,
            snapshot.data(),
            reading.voice,
          );
          if (feeling != null) more.add(feeling);
        }
      }
      return more;
    });
  }

  @override
  Future<List<Feeling>> getMine() async {
    return _connection.ask((firestore, auth) async {
      final uid = auth.currentUser?.uid;
      if (uid == null) return const [];
      // Les règles refusent la liste sans ce filtre, qui a son index dans
      // firestore.indexes.json.
      final voices = await firestore
          .collectionGroup('voices')
          .where('uid', isEqualTo: uid)
          .get(_online);
      final found = await Future.wait([
        for (final snapshot in voices.docs)
          _chosen(
            firestore,
            snapshot.reference.parent.parent!.id,
            _Voice.of(snapshot.data()),
          ),
      ]);
      return [for (final feelings in found) ...feelings];
    });
  }

  /// Le ressenti que j'ai écrit sur une pierre et ceux que j'y ai votés.
  static Future<List<Feeling>> _chosen(
    FirebaseFirestore firestore,
    String stoneId,
    _Voice voice,
  ) async {
    final feelings = await Future.wait([
      for (final MapEntry(key: id, value: names) in voice.choices.entries)
        _feelings(firestore, stoneId).doc(id).get(_online).then((snapshot) {
          final data = snapshot.data();
          final feeling = data == null
              ? null
              : _fromMap(stoneId, id, data, voice);
          if (id == voice.mine) return feeling;
          if (feeling != null &&
              !feeling.hidden &&
              !voice.reported.contains(id)) {
            return feeling;
          }
          return Feeling.gone(
            id: id,
            stoneId: stoneId,
            words: _known(FeelingWord.values, names.split(',')),
            chakras: _known(Chakra.values, names.split(',')),
          );
        }),
    ]);
    return [...feelings.nonNulls];
  }

  @override
  Future<List<Feeling>> getLatest() async {
    if (_latest case final kept?
        when _now().difference(kept.readAt) < latestKept) {
      return kept.feelings;
    }
    final changes = _changes;
    return _connection.ask((firestore, auth) async {
      final uid = auth.currentUser?.uid;
      // Les règles refusent la liste sans ce filtre ni cette limite. Son index,
      // sur tout le groupe, est dans firestore.indexes.json.
      final list = await firestore
          .collectionGroup('feelings')
          .where('hidden', isEqualTo: false)
          .orderBy('date', descending: true)
          .limit(FeelingRepository.maxLatest)
          .get(_online);
      String stoneOf(DocumentSnapshot<_Json> snapshot) =>
          snapshot.reference.parent.parent!.id;
      final voices = uid == null
          ? const <String, _Voice>{}
          : Map.fromEntries(
              await Future.wait([
                for (final stoneId in {
                  for (final snapshot in list.docs) stoneOf(snapshot),
                })
                  _voiceRef(firestore, stoneId, uid)
                      .get(_online)
                      .then(
                        (snapshot) =>
                            MapEntry(stoneId, _Voice.of(snapshot.data())),
                      ),
              ]),
            );
      final feelings = <Feeling>[];
      for (final snapshot in list.docs) {
        final stoneId = stoneOf(snapshot);
        final voice = voices[stoneId] ?? const _Voice();
        if (voice.reported.contains(snapshot.id)) continue;
        final feeling = _fromMap(stoneId, snapshot.id, snapshot.data(), voice);
        if (feeling != null) feelings.add(feeling);
      }
      if (changes == _changes) {
        _latest = (readAt: _now(), feelings: feelings);
      }
      return feelings;
    });
  }

  /// Fait suivre à la liste gardée ce que je viens de changer, sans la relire.
  void _updateLatest(List<Feeling> Function(List<Feeling> feelings) change) {
    _changes++;
    if (_latest case final kept?) {
      _latest = (readAt: kept.readAt, feelings: change(kept.feelings));
    }
  }

  static List<Feeling> _without(List<Feeling> feelings, Feeling feeling) => [
    for (final other in feelings)
      if (other.id != feeling.id) other,
  ];

  @override
  Map<String, StoneTrends>? get knownTrends => _trends?.trends;

  @override
  Future<Map<String, StoneTrends>> getTrends() async {
    if (_trends case final kept?
        when _now().difference(kept.readAt) < trendsKept) {
      return kept.trends;
    }
    // Une page ouverte par son adresse et l'accueil, construit dessous, les
    // demandent en même temps : une seule lecture pour les deux. Partie avant ce
    // que je viens d'écrire, elle ne le compterait pas.
    if (_readingTrends case final reading? when reading.changes == _changes) {
      return reading.trends;
    }
    final reading = (changes: _changes, trends: _readTrends());
    _readingTrends = reading;
    try {
      return await reading.trends;
    } finally {
      if (identical(_readingTrends?.trends, reading.trends)) {
        _readingTrends = null;
      }
    }
  }

  Future<Map<String, StoneTrends>> _readTrends() {
    final changes = _changes;
    return _connection.ask((firestore, _) async {
      final data = (await _trendsRef(firestore).get(_online)).data();
      final trends = {
        for (final MapEntry(key: stoneId, :value)
            in (data?['stones'] as _Json? ?? const {}).entries)
          if (value case {
            'people': final int people && > 0,
            'words': final _Json words,
          })
            stoneId: StoneTrends(
              stoneId: stoneId,
              people: people,
              words: {
                for (final word in FeelingWord.values)
                  word: words[word.name] as int? ?? 0,
              },
              chakras: {
                for (final chakra in Chakra.values)
                  chakra: words[chakra.name] as int? ?? 0,
              },
            ),
      };
      if (changes == _changes) _trends = (readAt: _now(), trends: trends);
      return trends;
    });
  }

  /// Une écriture faite, ou peut-être faite : les tendances sont à relire.
  Future<void> _write(
    FirebaseFirestore firestore,
    TransactionHandler<void> change,
  ) async {
    try {
      await retryRefused(() => firestore.runTransaction(change));
    } finally {
      _changes++;
      _trends = null;
    }
  }

  @override
  Future<Feeling> publish({
    required String stoneId,
    required String author,
    required Set<FeelingWord> words,
    Set<Chakra> chakras = const {},
    String text = '',
  }) async {
    if (words.isEmpty) throw ArgumentError.value(words, 'words', 'vide');
    return _connection.ask((firestore, _) async {
      final uid = await _connection.signIn();
      final feelings = _feelings(firestore, stoneId);
      final sorted = [
        for (final word in FeelingWord.values)
          if (words.contains(word)) word,
      ];
      final sortedChakras = [
        for (final chakra in Chakra.values)
          if (chakras.contains(chakra)) chakra,
      ];
      final data = {
        'words': [for (final word in sorted) word.name],
        if (sortedChakras.isNotEmpty)
          'chakras': [for (final chakra in sortedChakras) chakra.name],
      };
      final ref = feelings.doc();
      // Sinon il reviendrait plus bas, comme celui d'un autre.
      _readings[stoneId]?.seen.add(ref.id);
      await _write(firestore, (transaction) async {
        final voiceRef = _voiceRef(firestore, stoneId, uid);
        final voice = _Voice.of((await transaction.get(voiceRef)).data());
        if (voice.mine case final previous?) {
          transaction.delete(feelings.doc(previous));
        }
        transaction.set(ref, {
          'author': author,
          ...data,
          'text': text,
          'date': FieldValue.serverTimestamp(),
          'votes': 0,
          'reports': 0,
          'hidden': false,
        });
        _saveVoice(
          transaction,
          voiceRef,
          stoneId,
          before: voice,
          after: _Voice(
            choices: {
              for (final MapEntry(:key, :value) in voice.choices.entries)
                if (key != voice.mine) key: value,
              ref.id: _said(data),
            },
            mine: ref.id,
            reported: voice.reported,
          ),
        );
      });
      final published = Feeling(
        id: ref.id,
        stoneId: stoneId,
        author: author,
        words: sorted,
        chakras: sortedChakras,
        date: DateTime.now(),
        text: text,
        mine: true,
      );
      _updateLatest(
        (feelings) => [
          published,
          for (final other in feelings)
            if (!other.mine || other.stoneId != stoneId) other,
        ].take(FeelingRepository.maxLatest).toList(),
      );
      return published;
    });
  }

  @override
  Future<void> delete(Feeling feeling) async {
    return _connection.ask((firestore, _) async {
      final uid = await _connection.signIn();
      await _write(firestore, (transaction) async {
        final voiceRef = _voiceRef(firestore, feeling.stoneId, uid);
        final voice = _Voice.of((await transaction.get(voiceRef)).data());
        if (voice.mine != feeling.id) {
          // Déjà supprimé ou remplacé, d'un autre onglet.
          if (feeling.mine) return;
          throw StateError('Ce ressenti est à quelqu\'un d\'autre.');
        }
        transaction.delete(
          _feelings(firestore, feeling.stoneId).doc(feeling.id),
        );
        _saveVoice(
          transaction,
          voiceRef,
          feeling.stoneId,
          before: voice,
          after: _Voice(
            choices: {...voice.choices}..remove(feeling.id),
            reported: voice.reported,
          ),
        );
      });
      _updateLatest((feelings) => _without(feelings, feeling));
    });
  }

  @override
  Future<void> setVote(Feeling feeling, {required bool voted}) async {
    return _connection.ask((firestore, _) async {
      final uid = await _connection.signIn();
      // Levée dans la transaction, l'exception ne ressortirait pas telle quelle sur
      // le web.
      var gone = false;
      await _write(firestore, (transaction) async {
        final voiceRef = _voiceRef(firestore, feeling.stoneId, uid);
        final feelingRef = _feelings(
          firestore,
          feeling.stoneId,
        ).doc(feeling.id);
        final voice = _Voice.of((await transaction.get(voiceRef)).data());
        if (voice.choices.containsKey(feeling.id) == voted) return;
        // On peut retirer son vote d'un ressenti disparu, pas l'y ajouter.
        final data = voted
            ? await readShown(transaction, feelingRef)
            : (await transaction.get(feelingRef)).data();
        gone = data == null && voted;
        if (gone) return;
        if (data != null) {
          transaction.update(feelingRef, {
            'votes': FieldValue.increment(voted ? 1 : -1),
          });
        }
        final choices = {...voice.choices}..remove(feeling.id);
        if (voted) choices[feeling.id] = _said(data!);
        _saveVoice(
          transaction,
          voiceRef,
          feeling.stoneId,
          before: voice,
          after: _Voice(
            choices: choices,
            mine: voice.mine,
            reported: voice.reported,
          ),
          voted: feeling.id,
        );
      });
      _updateLatest(
        (feelings) => gone
            ? _without(feelings, feeling)
            : [
                for (final other in feelings)
                  other.id == feeling.id ? other.withVote(voted) : other,
              ],
      );
      if (gone) throw const GoneException();
    });
  }

  @override
  Future<void> report(Feeling feeling) async {
    return _connection.ask((firestore, _) async {
      final uid = await _connection.signIn();
      await retryRefused(
        () => firestore.runTransaction((transaction) async {
          final voiceRef = _voiceRef(firestore, feeling.stoneId, uid);
          final feelingRef = _feelings(
            firestore,
            feeling.stoneId,
          ).doc(feeling.id);
          final voice = _Voice.of((await transaction.get(voiceRef)).data());
          if (voice.mine == feeling.id) {
            throw StateError('On ne signale pas le sien.');
          }
          if (voice.reported.contains(feeling.id)) return;
          final data = await readShown(transaction, feelingRef);
          if (data == null) return;
          final reports = (data['reports'] as int) + 1;
          transaction.update(feelingRef, {
            'reports': reports,
            'hidden': reports >= Feeling.maxReports,
          });
          _saveVoice(
            transaction,
            voiceRef,
            feeling.stoneId,
            before: voice,
            after: _Voice(
              choices: voice.choices,
              mine: voice.mine,
              reported: [...voice.reported, feeling.id],
            ),
          );
        }),
      );
      _updateLatest((feelings) => _without(feelings, feeling));
    });
  }

  /// Enregistre ma voix et ce qu'elle change aux tendances. Elles ne sont pas
  /// lues : deux personnes qui votent en même temps ne se gênent pas.
  static void _saveVoice(
    Transaction transaction,
    DocumentReference<_Json> ref,
    String stoneId, {
    required _Voice before,
    required _Voice after,
    String? voted,
  }) {
    transaction.set(ref, {
      // Répété du chemin, où une recherche sur toutes les pierres ne lit pas.
      'uid': ref.id,
      'choices': after.choices,
      'mine': ?after.mine,
      'voted': ?voted,
      if (after.reported.isNotEmpty) 'reported': after.reported,
    });
    final old = before.words;
    final words = after.words;
    final added = words.difference(old);
    final removed = old.difference(words);
    if (added.isEmpty && removed.isEmpty) return;
    transaction.set(_trendsRef(ref.firestore), {
      'stone': stoneId,
      'stones': {
        stoneId: {
          'people': FieldValue.increment(
            (words.isEmpty ? 0 : 1) - (old.isEmpty ? 0 : 1),
          ),
          'words': {
            for (final word in added) word: FieldValue.increment(1),
            for (final word in removed) word: FieldValue.increment(-1),
          },
        },
      },
    }, SetOptions(merge: true));
  }

  static DocumentReference<_Json> _trendsRef(FirebaseFirestore firestore) =>
      firestore.doc('trends/all');

  static CollectionReference<_Json> _feelings(
    FirebaseFirestore firestore,
    String stoneId,
  ) => firestore.collection('stones/$stoneId/feelings');

  static Future<QuerySnapshot<_Json>> _first(
    FirebaseFirestore firestore,
    String stoneId, {
    required String by,
    required int limit,
    Enum? about,
    DocumentSnapshot<_Json>? after,
  }) {
    // Les règles refusent une liste qui pourrait en contenir un masqué. Ces
    // filtres et chaque tri ont leur index dans firestore.indexes.json.
    Query<_Json> query = _feelings(
      firestore,
      stoneId,
    ).where('hidden', isEqualTo: false);
    if (about != null) {
      query = query.where(_fieldOf(about), arrayContains: about.name);
    }
    query = query.orderBy(by, descending: true);
    if (after != null) query = query.startAfterDocument(after);
    return query.limit(limit).get(_online);
  }

  /// Où un ressenti garde ce mot ou ce chakra.
  static String _fieldOf(Enum about) => about is Chakra ? 'chakras' : 'words';

  static DocumentReference<_Json> _voiceRef(
    FirebaseFirestore firestore,
    String stoneId,
    String uid,
  ) => firestore.doc('stones/$stoneId/voices/$uid');

  /// Ce qu'un ressenti fait compter, comme ma voix le garde : ses mots, puis
  /// ses chakras.
  static String _said(_Json feeling) => [
    ...feeling['words'] as List,
    ...feeling['chakras'] as List? ?? const [],
  ].join(',');

  /// Les noms que cette version de l'appli connaît, dans l'ordre de [all].
  static List<T> _known<T extends Enum>(List<T> all, List names) => [
    for (final one in all)
      if (names.contains(one.name)) one,
  ];

  /// Null si cette version de l'appli ne connaît aucun de ses mots.
  static Feeling? _fromMap(
    String stoneId,
    String id,
    _Json data,
    _Voice voice,
  ) {
    final words = _known(FeelingWord.values, data['words'] as List);
    if (words.isEmpty) return null;
    final mine = voice.mine == id;
    return Feeling(
      id: id,
      stoneId: stoneId,
      author: data['author'] as String,
      words: words,
      chakras: _known(Chakra.values, data['chakras'] as List? ?? const []),
      date: (data['date'] as Timestamp).toDate(),
      text: data['text'] as String,
      votes: data['votes'] as int,
      voted: !mine && voice.choices.containsKey(id),
      mine: mine,
      hidden: data['hidden'] as bool,
    );
  }
}

/// Ce qui est déjà lu des ressentis d'une pierre, pour lire la suite.
class _Reading {
  _Reading(this.voice);

  /// La mienne à l'ouverture. Ce que je vote ou signale ensuite est déjà lu.
  final _Voice voice;

  /// Tous ceux déjà lus, même signalés ou illisibles : ils ne reviennent pas.
  final Set<String> seen = {};

  /// Par choix (null : tous), le dernier lu et si c'était la fin.
  final Map<Enum?, DocumentSnapshot<_Json>> _last = {};
  final Set<Enum?> _ended = {};

  /// Du plus voté au moins voté, sans trou : ceux lus sans choix.
  final List<DocumentSnapshot<_Json>> _ranked = [];

  void add(
    Enum? about,
    List<DocumentSnapshot<_Json>> found, {
    required bool last,
  }) {
    if (found.isNotEmpty) _last[about] = found.last;
    if (about == null) _ranked.addAll(found);
    if (last) _ended.add(about);
  }

  bool mayHaveMore(Enum? about) =>
      !_ended.contains(null) && !_ended.contains(about);

  /// Après lequel reprendre : le moins voté de ceux qui parlent de [about], lu
  /// pour ce choix ou sans choix. Null : aucun encore, on part du début.
  DocumentSnapshot<_Json>? lastAbout(Enum? about) {
    final own = _last[about];
    if (about == null) return own;
    final field = FirebaseFeelingRepository._fieldOf(about);
    final ranked = _ranked
        .where(
          (snapshot) => (snapshot.data()![field] as List? ?? const []).contains(
            about.name,
          ),
        )
        .lastOrNull;
    if (own == null || ranked == null) return own ?? ranked;
    return _compare(own, ranked) > 0 ? own : ranked;
  }

  /// Dans l'ordre de Firestore : à égalité de votes, par identifiant, à l'envers.
  static int _compare(DocumentSnapshot<_Json> a, DocumentSnapshot<_Json> b) {
    final byVotes = (b.data()!['votes'] as int).compareTo(
      a.data()!['votes'] as int,
    );
    return byVotes != 0 ? byVotes : b.id.compareTo(a.id);
  }
}

/// Tout ce qu'une personne dit d'une pierre : le ressenti qu'elle a écrit et
/// ceux qu'elle a votés ou signalés.
class _Voice {
  const _Voice({this.choices = const {}, this.mine, this.reported = const []});

  factory _Voice.of(_Json? data) => _Voice(
    choices: {...?(data?['choices'] as Map?)?.cast<String, String>()},
    mine: data?['mine'] as String?,
    reported: [...?(data?['reported'] as List?)?.cast<String>()],
  );

  /// Identifiant du ressenti → ses mots et ses chakras, séparés par des
  /// virgules.
  final Map<String, String> choices;

  /// Celui que j'ai écrit.
  final String? mine;

  /// Ceux que j'ai signalés, dans l'ordre.
  final List<String> reported;

  /// Chaque mot et chaque chakra une fois : c'est ce qui compte dans les tendances.
  Set<String> get words => {
    for (final words in choices.values) ...words.split(','),
  };
}
