import 'dart:async';
import 'dart:convert';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/repositories/note_repository.dart';
import 'package:edelsten/core/repositories/request_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/backup_files.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Un catalogue inventé, à la place du fichier livré.
class FakeBundle extends CachingAssetBundle {
  FakeBundle(this.json);

  /// Null : lecture impossible.
  String? json;
  int reads = 0;

  @override
  Future<ByteData> load(String key) async {
    reads++;
    final json = this.json;
    if (json == null) throw StateError('fichier illisible');
    return ByteData.sublistView(utf8.encode(json));
  }
}

/// Un fichier de citations inventées, une par texte.
String sampleQuotes(List<String> texts) => jsonEncode([
  for (final text in texts)
    {
      'text': text,
      'author': 'Auteur de $text',
      'work': 'Œuvre',
      'url': 'https://example.org/$text',
    },
]);

/// Remplace le stockage de l'appareil par une mémoire.
void useMemoryStore({List<String>? favorites}) {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData({
        UserRepository.favoritesKey: ?favorites,
      });
}

/// Un stockage dont on déclenche les pannes.
class FlakyUsers extends UserRepository {
  FlakyUsers(this.saved);

  Set<String> saved;
  bool canRead = true;
  bool canWrite = true;

  @override
  Future<Set<String>> getFavorites() async =>
      canRead ? {...saved} : throw StateError('illisible');

  @override
  Future<void> saveFavorites(Set<String> stoneIds) async =>
      canWrite ? saved = stoneIds : throw StateError('plein');
}

/// Des notes dont on déclenche les pannes.
class FlakyNotes extends NoteRepository {
  bool working = true;

  Future<T> _try<T>(Future<T> Function() action) async =>
      working ? await action() : throw StateError('en panne');

  @override
  Future<List<Note>> getNotes() => _try(super.getNotes);

  @override
  Future<void> save({String? id, required String text, String? stoneId}) =>
      _try(() => super.save(id: id, text: text, stoneId: stoneId));

  @override
  Future<void> delete(String id) => _try(() => super.delete(id));

  @override
  Future<({int added, int conflicts})> addMissing(List<Note> others) =>
      _try(() => super.addMissing(others));
}

/// Un seul fichier, qu'on écrit puis qu'on choisit.
class FakeBackupFiles extends BackupFiles {
  String? name;

  /// Null : on renonce à choisir.
  String? content;
  bool working = true;

  /// Faux : on referme le menu sans rien ranger.
  bool accepted = true;

  @override
  Future<bool> save(String name, String content, {Rect? origin}) async {
    if (!working) throw StateError('en panne');
    if (!accepted) return false;
    this.name = name;
    this.content = content;
    return true;
  }

  @override
  Future<Uint8List?> pick() async {
    if (!working) throw StateError('en panne');
    final content = this.content;
    return content == null ? null : utf8.encode(content);
  }
}

/// Un vieux navigateur, qui ne dit pas qu'on a renoncé à choisir.
class NeverPicked extends FakeBackupFiles {
  @override
  Future<Uint8List?> pick() => Completer<Uint8List?>().future;
}

/// Un dépôt de ressentis dont on déclenche les pannes.
class FlakyFeelings implements FeelingRepository {
  FlakyFeelings(this._real);

  final FeelingRepository _real;
  bool working = true;

  /// La panne.
  Exception error = Exception('en panne');
  int trendReads = 0;
  int feelingReads = 0;
  int moreReads = 0;

  /// Faux : seuls les derniers ressentis de l'accueil sont illisibles.
  bool latestWorking = true;
  int latestReads = 0;

  /// Un réseau lent : publier attend qu'on l'ouvre.
  Completer<void>? publishGate;

  Future<T> _try<T>(Future<T> Function() action) async =>
      working ? await action() : throw error;

  @override
  late bool isSample = _real.isSample;

  @override
  Future<List<Feeling>> getFeelings(String stoneId) {
    feelingReads++;
    return _try(() => _real.getFeelings(stoneId));
  }

  @override
  bool mayHaveMore(String stoneId, {Enum? about}) =>
      _real.mayHaveMore(stoneId, about: about);

  @override
  Future<List<Feeling>> getMore(String stoneId, {Enum? about}) {
    moreReads++;
    return _try(() => _real.getMore(stoneId, about: about));
  }

  @override
  Future<List<Feeling>> getMine() => _try(_real.getMine);

  @override
  Future<List<Feeling>> getLatest() {
    latestReads++;
    return latestWorking ? _try(_real.getLatest) : Future.error(error);
  }

  @override
  Map<String, StoneTrends>? get knownTrends => _real.knownTrends;

  @override
  Future<Map<String, StoneTrends>> getTrends() {
    trendReads++;
    return _try(_real.getTrends);
  }

  @override
  Future<Feeling> publish({
    required String stoneId,
    required String author,
    required Set<FeelingWord> words,
    Set<Chakra> chakras = const {},
    String text = '',
  }) => _try(() async {
    await publishGate?.future;
    return _real.publish(
      stoneId: stoneId,
      author: author,
      words: words,
      chakras: chakras,
      text: text,
    );
  });

  @override
  Future<void> delete(Feeling feeling) => _try(() => _real.delete(feeling));

  @override
  Future<void> setVote(Feeling feeling, {required bool voted}) =>
      _try(() => _real.setVote(feeling, voted: voted));

  @override
  Future<void> report(Feeling feeling) => _try(() => _real.report(feeling));
}

/// Un dépôt de corrections dont on déclenche les pannes.
class FlakyCorrections implements CorrectionRepository {
  FlakyCorrections(this._real);

  final CorrectionRepository _real;
  bool working = true;

  /// La panne.
  Exception error = Exception('en panne');
  int reads = 0;

  Future<T> _try<T>(Future<T> Function() action) async =>
      working ? await action() : throw error;

  @override
  late bool isSample = _real.isSample;

  @override
  Future<List<Correction>> getCorrections(String stoneId) {
    reads++;
    return _try(() => _real.getCorrections(stoneId));
  }

  @override
  Future<List<Correction>> getMine() => _try(_real.getMine);

  /// Combien de fois les autres noms ont été demandés.
  int nameReads = 0;

  @override
  Future<List<Correction>> getAdoptedNames() {
    nameReads++;
    return _try(_real.getAdoptedNames);
  }

  @override
  Future<PendingList> getPending({bool older = false}) {
    reads++;
    return _try(() => _real.getPending(older: older));
  }

  @override
  Future<Correction> propose({
    required String stoneId,
    required StoneField field,
    required String value,
    required String source,
    required String author,
    String license = '',
  }) => _try(
    () => _real.propose(
      stoneId: stoneId,
      field: field,
      value: value,
      source: source,
      author: author,
      license: license,
    ),
  );

  @override
  Future<void> delete(Correction correction) =>
      _try(() => _real.delete(correction));

  @override
  Future<void> setApproval(Correction correction, {required bool approved}) =>
      _try(() => _real.setApproval(correction, approved: approved));

  @override
  Future<void> report(Correction correction) =>
      _try(() => _real.report(correction));
}

/// Un dépôt de demandes de pierres dont on déclenche les pannes.
class FlakyRequests implements RequestRepository {
  FlakyRequests(this._real);

  final RequestRepository _real;
  bool working = true;

  /// La panne.
  Exception error = Exception('en panne');

  Future<T> _try<T>(Future<T> Function() action) async =>
      working ? await action() : throw error;

  @override
  late bool isSample = _real.isSample;

  @override
  Future<List<StoneRequest>> getRequests() => _try(_real.getRequests);

  @override
  Future<List<StoneRequest>> getMine() => _try(_real.getMine);

  @override
  Future<Set<String>> getAsked() => _try(_real.getAsked);

  @override
  Future<StoneRequest> support(String name) => _try(() => _real.support(name));

  @override
  Future<void> withdraw(StoneRequest request) =>
      _try(() => _real.withdraw(request));

  @override
  Future<void> report(StoneRequest request) =>
      _try(() => _real.report(request));
}
