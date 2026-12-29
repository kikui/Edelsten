import 'dart:convert';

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
