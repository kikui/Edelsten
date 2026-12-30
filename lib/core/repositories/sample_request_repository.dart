import 'dart:convert';

import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/stone_request.dart';
import 'package:edelsten/core/repositories/request_repository.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Les demandes d'une communauté inventée, livrées avec l'appli. Les miennes
/// s'y ajoutent, mais restent sur l'appareil.
class SampleRequestRepository implements RequestRepository {
  SampleRequestRepository({AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  static const String samplePath = 'assets/data/sample_requests.json';
  static const String supportsKey = 'myRequests';
  static const String reportsKey = 'myRequestReports';

  final AssetBundle _bundle;
  late final SharedPreferencesAsync _store = SharedPreferencesAsync();

  Future<_Community>? _loading;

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
    final sample = jsonDecode(utf8.decode(Uint8List.sublistView(data))) as List;
    final mine = jsonDecode(await _store.getString(supportsKey) ?? '[]');
    Map<String, StoneRequest> byId(List list) => {
      for (final data in list)
        if (_fromMap(data as Map) case final request) request.id: request,
    };
    return (
      others: byId(sample),
      mine: byId(mine as List),
      reports: {...?await _store.getStringList(reportsKey)},
    );
  }

  /// Une demande que je soutiens, comptée avec les autres.
  static StoneRequest _supported(_Community community, StoneRequest mine) =>
      community.others[mine.id]?.withSupport(true) ??
      StoneRequest(name: mine.name, date: mine.date, supported: true);

  @override
  Future<List<StoneRequest>> getRequests() async {
    final community = await _load();
    final (:others, :mine, :reports) = community;
    final shown = [
      for (final request in others.values)
        if (!mine.containsKey(request.id) && !reports.contains(request.id))
          request,
    ]..sort((a, b) => b.supports.compareTo(a.supports));
    return [...await getMine(), ...shown.take(RequestRepository.shown)];
  }

  @override
  Future<List<StoneRequest>> getMine() async {
    final community = await _load();
    return [
      for (final request in community.mine.values)
        _supported(community, request),
    ];
  }

  @override
  Future<Set<String>> getAsked() async => {...(await _load()).mine.keys};

  @override
  Future<StoneRequest> support(String name) async {
    final community = await _load();
    final (:others, :mine, :reports) = community;
    final id = StoneRequest.idOf(name);
    if (reports.contains(id)) throw const GoneException();
    if (!mine.containsKey(id)) {
      if (mine.length >= StoneRequest.maxSupported) {
        throw StateError('Trop de demandes.');
      }
      final now = DateTime.now();
      mine[id] = StoneRequest(
        name: others[id]?.name ?? name,
        date: DateTime(now.year, now.month, now.day),
      );
      await _saveOr(() => mine.remove(id), () => _saveMine(mine));
    }
    return _supported(community, mine[id]!);
  }

  @override
  Future<void> withdraw(StoneRequest request) async {
    final mine = (await _load()).mine;
    final removed = mine.remove(request.id);
    if (removed == null) return;
    await _saveOr(() => mine[request.id] = removed, () => _saveMine(mine));
  }

  /// La communauté est inventée : je suis seul à pouvoir signaler.
  @override
  Future<void> report(StoneRequest request) async {
    final (others: _, :mine, :reports) = await _load();
    final id = request.id;
    if (mine.containsKey(id)) throw StateError('Je la soutiens.');
    if (!reports.add(id)) return;
    await _saveOr(
      () => reports.remove(id),
      () => _store.setStringList(reportsKey, reports.toList()),
    );
  }

  Future<void> _saveMine(Map<String, StoneRequest> mine) => _store.setString(
    supportsKey,
    jsonEncode([
      for (final request in mine.values)
        {
          'name': request.name,
          'date': request.date.toIso8601String().substring(0, 10),
        },
    ]),
  );

  /// La mémoire change avant l'enregistrement : deux changements rapprochés ne
  /// s'écrasent pas. Un échec annule le sien.
  static Future<void> _saveOr(
    void Function() undo,
    Future<void> Function() save,
  ) async {
    try {
      await save();
    } catch (_) {
      undo();
      rethrow;
    }
  }

  static StoneRequest _fromMap(Map data) => StoneRequest(
    name: data['name'] as String,
    date: DateTime.parse(data['date'] as String),
    supports: data['supports'] as int? ?? 1,
  );
}

/// Tout ce que le dépôt garde en mémoire, par identifiant.
typedef _Community = ({
  Map<String, StoneRequest> others,
  Map<String, StoneRequest> mine,
  Set<String> reports,
});
