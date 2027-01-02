import 'dart:convert';

import 'package:edelsten/core/models/correction.dart';
import 'package:edelsten/core/models/stone_field.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Les corrections d'une communauté inventée, livrées avec l'appli. Les miennes
/// et mes approbations s'y ajoutent, mais restent sur l'appareil.
class SampleCorrectionRepository implements CorrectionRepository {
  SampleCorrectionRepository({AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  static const String samplePath = 'assets/data/sample_corrections.json';
  static const String mineKey = 'myCorrections';
  static const String approvalsKey = 'myApprovals';
  static const String reportsKey = 'myCorrectionReports';

  final AssetBundle _bundle;
  late final SharedPreferencesAsync _store = SharedPreferencesAsync();

  Future<_Community>? _loading;

  /// Combien à approuver : plus à chaque fois qu'on demande les anciennes.
  int _pendingShown = CorrectionRepository.maxPending;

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
    final mine = jsonDecode(await _store.getString(mineKey) ?? '[]') as List;
    return (
      others: [for (final data in sample) _fromMap(data as Map, mine: false)],
      mine: {
        for (final data in mine)
          if (_fromMap(data as Map, mine: true) case final correction)
            correction.id: correction,
      },
      approvals: {...?await _store.getStringList(approvalsKey)},
      reports: {...?await _store.getStringList(reportsKey)},
    );
  }

  @override
  Future<List<Correction>> getCorrections(String stoneId) async {
    final community = await _load();
    return [
      for (final correction in community.mine.values)
        if (correction.stoneId == stoneId) correction,
      for (final correction in community.others)
        if (correction.stoneId == stoneId &&
            !community.reports.contains(correction.id))
          correction.withApproval(community.approvals.contains(correction.id)),
    ];
  }

  @override
  Future<List<Correction>> getMine() async {
    final community = await _load();
    return [
      ...community.mine.values,
      for (final correction in community.others)
        if (community.approvals.contains(correction.id))
          community.reports.contains(correction.id)
              ? Correction.gone(id: correction.id, stoneId: correction.stoneId)
              : correction.withApproval(true),
    ];
  }

  @override
  Future<List<Correction>> getAdoptedNames() async {
    final community = await _load();
    return [
      for (final correction in community.others)
        if (correction.field == StoneField.otherNames &&
            !community.reports.contains(correction.id))
          if (correction.withApproval(
                community.approvals.contains(correction.id),
              )
              case final name when name.adopted)
            name,
    ];
  }

  @override
  Future<PendingList> getPending({bool older = false}) async {
    final community = await _load();
    if (older) _pendingShown += CorrectionRepository.maxPending;
    final pending = [
      for (final correction in community.others)
        if (!correction.adopted &&
            !community.approvals.contains(correction.id) &&
            !community.reports.contains(correction.id))
          correction,
    ]..sort((a, b) => b.date.compareTo(a.date));
    return (
      corrections: pending.take(_pendingShown).toList(),
      more: pending.length > _pendingShown,
    );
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
    final mine = (await _load()).mine;
    final now = DateTime.now();
    final correction = Correction(
      id: '$stoneId/${field.name}',
      stoneId: stoneId,
      field: field,
      value: value,
      source: source,
      license: license,
      author: author,
      date: DateTime(now.year, now.month, now.day),
      mine: true,
    );
    if (mine.containsKey(correction.id)) throw StateError('Déjà proposée.');
    await _change(
      () => mine[correction.id] = correction,
      () => mine.remove(correction.id),
      () => _saveMine(mine),
    );
    return correction;
  }

  @override
  Future<void> delete(Correction correction) async {
    if (!correction.mine) throw StateError('Cette correction est à un autre.');
    final mine = (await _load()).mine;
    await _change(
      () => mine.remove(correction.id),
      () => mine[correction.id] = correction,
      () => _saveMine(mine),
    );
  }

  Future<void> _saveMine(Map<String, Correction> mine) => _store.setString(
    mineKey,
    jsonEncode([for (final correction in mine.values) _toMap(correction)]),
  );

  @override
  Future<void> setApproval(
    Correction correction, {
    required bool approved,
  }) async {
    if (correction.mine) throw StateError('On n’approuve pas la sienne.');
    await _mark((await _load()).approvals, approvalsKey, correction, approved);
  }

  /// La communauté est inventée : je suis seul à pouvoir signaler.
  @override
  Future<void> report(Correction correction) async {
    if (correction.mine) throw StateError('On ne signale pas la sienne.');
    await _mark((await _load()).reports, reportsKey, correction, true);
  }

  Future<void> _mark(
    Set<String> ids,
    String key,
    Correction correction,
    bool marked,
  ) async {
    final id = correction.id;
    if (ids.contains(id) == marked) return;
    void put(bool marked) => marked ? ids.add(id) : ids.remove(id);
    await _change(
      () => put(marked),
      () => put(!marked),
      () => _store.setStringList(key, ids.toList()),
    );
  }

  /// La mémoire change avant l'enregistrement : deux changements rapprochés ne
  /// s'écrasent pas. Un échec annule le sien.
  static Future<void> _change(
    void Function() apply,
    void Function() undo,
    Future<void> Function() save,
  ) async {
    apply();
    try {
      await save();
    } catch (_) {
      undo();
      rethrow;
    }
  }

  static Correction _fromMap(Map data, {required bool mine}) {
    final stoneId = data['stone'] as String;
    final field = data['field'] as String;
    final author = data['author'] as String;
    return Correction(
      // Un pseudo d'exemple ne corrige qu'une fois une même donnée.
      id: mine ? '$stoneId/$field' : '$stoneId/$field/$author',
      stoneId: stoneId,
      field: StoneField.values.byName(field),
      value: data['value'] as String,
      source: data['source'] as String,
      license: data['license'] as String? ?? '',
      author: author,
      date: DateTime.parse(data['date'] as String),
      approvals: data['approvals'] as int? ?? 0,
      mine: mine,
    );
  }

  static Map<String, Object> _toMap(Correction correction) => {
    'stone': correction.stoneId,
    'field': correction.field.name,
    'value': correction.value,
    'source': correction.source,
    if (correction.isPicture) 'license': correction.license,
    'author': correction.author,
    'date': correction.date.toIso8601String().substring(0, 10),
  };
}

/// Tout ce que le dépôt garde en mémoire ; `mine` va par identifiant.
typedef _Community = ({
  List<Correction> others,
  Map<String, Correction> mine,
  Set<String> approvals,
  Set<String> reports,
});
