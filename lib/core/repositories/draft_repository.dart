import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Ce que j'ai rempli sans pouvoir le publier, un brouillon par formulaire et
/// par pierre. Sur l'appareil seulement.
class DraftRepository {
  static const String prefix = 'draft/';

  // Ouvert au premier usage : l'appli doit démarrer même sans stockage.
  late final SharedPreferencesAsync _store = SharedPreferencesAsync();

  /// Null : aucun, ou illisible.
  Future<Map<String, dynamic>?> read(String id) async {
    final json = await _store.getString('$prefix$id');
    if (json == null) return null;
    try {
      return jsonDecode(json) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String id, Map<String, dynamic> draft) =>
      _store.setString('$prefix$id', jsonEncode(draft));

  Future<void> remove(String id) => _store.remove('$prefix$id');
}
