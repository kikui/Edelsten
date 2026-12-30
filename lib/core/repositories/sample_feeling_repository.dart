import 'dart:convert';

import 'package:edelsten/core/models/chakra.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/models/feeling_word.dart';
import 'package:edelsten/core/models/stone_trends.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Une communauté inventée, livrée avec l'appli. Ce que j'écris et mes votes
/// s'y ajoutent, mais restent sur l'appareil.
class SampleFeelingRepository implements FeelingRepository {
  SampleFeelingRepository({AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  static const String samplePath = 'assets/data/sample_feelings.json';
  static const String mineKey = 'myFeelings';
  static const String votesKey = 'myVotes';
  static const String reportsKey = 'myReports';

  final AssetBundle _bundle;
  late final SharedPreferencesAsync _store = SharedPreferencesAsync();

  Future<_Community>? _loading;

  /// Par pierre ouverte, ceux que [getMore] n'a pas encore rendus, les plus
  /// votés d'abord.
  final Map<String, List<Feeling>> _left = {};

  @override
  bool get isSample => true;

  /// Lue une seule fois ; une lecture ratée sera réessayée.
  Future<_Community> _load() async {
    final loading = _loading ??= _read();
    try {
      return await loading;
    } catch (_) {
      if (identical(_loading, loading)) _loading = null;
      rethrow;
    }
  }

  Future<_Community> _read() async {
    // Pas `loadString` : il garde aussi en mémoire une lecture ratée.
    final data = await _bundle.load(samplePath);
    final sample = jsonDecode(
      utf8.decode(Uint8List.sublistView(data)),
    ) as Map<String, dynamic>;
    final mine = jsonDecode(
      await _store.getString(mineKey) ?? '{}',
    ) as Map<String, dynamic>;
    return _Community(
      others: {
        for (final MapEntry(key: stoneId, value: feelings) in sample.entries)
          stoneId: [
            for (final feeling in feelings as List)
              _fromMap(stoneId, feeling as Map<String, dynamic>),
          ],
      },
      mine: {
        for (final MapEntry(key: stoneId, value: feeling) in mine.entries)
          stoneId: _fromMap(
            stoneId,
            feeling as Map<String, dynamic>,
            mine: true,
          ),
      },
      votes: {...?await _store.getStringList(votesKey)},
      reports: {...?await _store.getStringList(reportsKey)},
    );
  }

  @override
  Future<List<Feeling>> getFeelings(String stoneId) async {
    final community = await _load();
    final all = [
      for (final feeling in community.feelings(stoneId))
        if (!community.reports.contains(feeling.id)) feeling,
    ];
    // Les mêmes premiers qu'en ligne, où chaque lecture compte.
    final byVotes = [...all]..sort((a, b) => b.votes.compareTo(a.votes));
    final byDate = [...all]..sort((a, b) => b.date.compareTo(a.date));
    final first = {
      for (final feeling in [
        ...byVotes.take(FeelingRepository.mostVoted),
        ...byDate.take(FeelingRepository.mostRecent),
        ...all.where((feeling) => feeling.mine),
      ])
        feeling.id,
    };
    _left[stoneId] = [
      for (final feeling in byVotes)
        if (!first.contains(feeling.id)) feeling,
    ];
    return [
      for (final feeling in all)
        if (first.contains(feeling.id)) feeling,
    ];
  }

  @override
  bool mayHaveMore(String stoneId, {Enum? about}) =>
      _left[stoneId]?.any((feeling) => feeling.isAbout(about)) ?? false;

  @override
  Future<List<Feeling>> getMore(String stoneId, {Enum? about}) async {
    final left = _left[stoneId] ?? const <Feeling>[];
    final more = [
      ...left
          .where((feeling) => feeling.isAbout(about))
          .take(FeelingRepository.page),
    ];
    _left[stoneId] = [
      for (final feeling in left)
        if (!more.contains(feeling)) feeling,
    ];
    return more;
  }

  @override
  Future<List<Feeling>> getMine() async {
    final community = await _load();
    return [
      ...community.mine.values,
      for (final stoneId in community.others.keys)
        for (final feeling in community.feelings(stoneId))
          if (feeling.voted)
            community.reports.contains(feeling.id)
                ? Feeling.gone(
                    id: feeling.id,
                    stoneId: stoneId,
                    words: feeling.words,
                    chakras: feeling.chakras,
                  )
                : feeling,
    ];
  }

  @override
  Future<List<Feeling>> getLatest() async {
    final community = await _load();
    final all = [
      for (final stoneId in {...community.others.keys, ...community.mine.keys})
        for (final feeling in community.feelings(stoneId))
          if (!community.reports.contains(feeling.id)) feeling,
    ];
    // Les dates n'ont pas d'heure : le mien d'abord, puis un ordre fixe.
    all.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      if (byDate != 0) return byDate;
      if (a.mine != b.mine) return a.mine ? -1 : 1;
      return a.id.compareTo(b.id);
    });
    return all.take(FeelingRepository.maxLatest).toList();
  }

  @override
  Map<String, StoneTrends>? knownTrends;

  @override
  Future<Map<String, StoneTrends>> getTrends() async {
    final community = await _load();
    return knownTrends = {
      for (final stoneId in {...community.others.keys, ...community.mine.keys})
        stoneId: StoneTrends.count(stoneId, community.feelings(stoneId)),
    };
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
    final now = DateTime.now();
    final feeling = Feeling(
      id: stoneId,
      stoneId: stoneId,
      author: author,
      words: _sorted(FeelingWord.values, words),
      chakras: _sorted(Chakra.values, chakras),
      date: DateTime(now.year, now.month, now.day),
      text: text,
      mine: true,
    );
    await _setMine(stoneId, feeling);
    return feeling;
  }

  @override
  Future<void> delete(Feeling feeling) => _setMine(feeling.stoneId, null);

  // Dans toutes les écritures, la mémoire change avant l'enregistrement : deux
  // changements rapprochés ne s'écrasent pas. Un échec annule le sien.

  Future<void> _setMine(String stoneId, Feeling? feeling) async {
    final mine = (await _load()).mine;
    final previous = mine[stoneId];
    void put(Feeling? feeling) =>
        feeling == null ? mine.remove(stoneId) : mine[stoneId] = feeling;
    put(feeling);
    try {
      await _store.setString(
        mineKey,
        jsonEncode(mine.map((id, feeling) => MapEntry(id, _toMap(feeling)))),
      );
    } catch (_) {
      put(previous);
      rethrow;
    }
  }

  @override
  Future<void> setVote(Feeling feeling, {required bool voted}) async =>
      _mark((await _load()).votes, votesKey, feeling, voted);

  /// La communauté est inventée : je suis seul à pouvoir signaler.
  @override
  Future<void> report(Feeling feeling) async {
    if (feeling.mine) throw StateError('On ne signale pas le sien.');
    await _mark((await _load()).reports, reportsKey, feeling, true);
  }

  Future<void> _mark(
    Set<String> ids,
    String key,
    Feeling feeling,
    bool marked,
  ) async {
    final before = ids.contains(feeling.id);
    void put(bool marked) =>
        marked ? ids.add(feeling.id) : ids.remove(feeling.id);
    put(marked);
    try {
      await _store.setStringList(key, ids.toList());
    } catch (_) {
      put(before);
      rethrow;
    }
  }

  static List<T> _sorted<T>(List<T> all, Set<T> chosen) => [
    for (final one in all)
      if (chosen.contains(one)) one,
  ];

  static Feeling _fromMap(
    String stoneId,
    Map<String, dynamic> data, {
    bool mine = false,
  }) {
    final author = data['author'] as String;
    return Feeling(
      id: mine ? stoneId : '$stoneId/$author',
      stoneId: stoneId,
      author: author,
      words: _sorted(FeelingWord.values, {
        for (final word in data['words'] as List)
          FeelingWord.values.byName(word as String),
      }),
      chakras: _sorted(Chakra.values, {
        for (final chakra in data['chakras'] as List? ?? const [])
          Chakra.values.byName(chakra as String),
      }),
      date: DateTime.parse(data['date'] as String),
      text: data['text'] as String? ?? '',
      votes: data['votes'] as int? ?? 0,
      mine: mine,
    );
  }

  static Map<String, dynamic> _toMap(Feeling feeling) => {
    'author': feeling.author,
    'words': [for (final word in feeling.words) word.name],
    if (feeling.chakras.isNotEmpty)
      'chakras': [for (final chakra in feeling.chakras) chakra.name],
    'date': feeling.date.toIso8601String().substring(0, 10),
    'text': feeling.text,
  };
}

/// Tout ce que le dépôt garde en mémoire ; [mine] a une entrée par pierre.
class _Community {
  _Community({
    required this.others,
    required this.mine,
    required this.votes,
    required this.reports,
  });

  final Map<String, List<Feeling>> others;
  final Map<String, Feeling> mine;
  final Set<String> votes;
  final Set<String> reports;

  List<Feeling> feelings(String stoneId) => [
    ?mine[stoneId],
    for (final feeling in others[stoneId] ?? const <Feeling>[])
      feeling.withVote(votes.contains(feeling.id)),
  ];
}
