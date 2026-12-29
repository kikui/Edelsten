import 'dart:convert';

import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/repositories/note_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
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
}

/// Un dépôt de ressentis dont on déclenche les pannes.
class FlakyFeelings implements FeelingRepository {
  FlakyFeelings(this._real);

  final FeelingRepository _real;
  bool working = true;

  Future<T> _try<T>(Future<T> Function() action) async =>
      working ? await action() : throw StateError('en panne');

  @override
  bool get isSample => _real.isSample;

  @override
  Future<List<Feeling>> getFeelings(String stoneId) =>
      _try(() => _real.getFeelings(stoneId));

  @override
  Future<List<Feeling>> getMine() => _try(_real.getMine);

  @override
  Future<Map<String, StoneTrends>> getTrends() => _try(_real.getTrends);

  @override
  Future<Feeling> publish({
    required String stoneId,
    required String author,
    required Set<FeelingWord> words,
    String text = '',
  }) => _try(
    () => _real.publish(
      stoneId: stoneId,
      author: author,
      words: words,
      text: text,
    ),
  );

  @override
  Future<void> delete(Feeling feeling) => _try(() => _real.delete(feeling));

  @override
  Future<void> setVote(Feeling feeling, {required bool voted}) =>
      _try(() => _real.setVote(feeling, voted: voted));

  @override
  Future<void> report(Feeling feeling) => _try(() => _real.report(feeling));
}
