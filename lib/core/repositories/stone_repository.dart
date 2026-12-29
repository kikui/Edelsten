import 'dart:convert';

import 'package:edelsten/core/models/stone.dart';
import 'package:flutter/services.dart';

/// Le catalogue livré avec l'appli, en lecture seule.
class StoneRepository {
  StoneRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const String catalogPath = 'assets/data/stones.json';

  final AssetBundle _bundle;
  List<Stone>? _stones;

  /// Toutes les pierres, dans l'ordre du fichier.
  Future<List<Stone>> getAllStones() async => _stones ??= await _read();

  /// La pierre, ou null si elle n'est pas au catalogue.
  Future<Stone?> getOneStone(String stoneId) async {
    for (final stone in await getAllStones()) {
      if (stone.id == stoneId) return stone;
    }
    return null;
  }

  Future<List<Stone>> _read() async {
    // Pas `loadString` : il garde aussi en mémoire une lecture ratée.
    final data = await _bundle.load(catalogPath);
    final json = jsonDecode(utf8.decode(Uint8List.sublistView(data))) as List;
    return List.unmodifiable([
      for (final stone in json) Stone.fromMap(stone as Map<String, dynamic>),
    ]);
  }
}
