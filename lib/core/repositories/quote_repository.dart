import 'dart:convert';

import 'package:edelsten/core/models/quote.dart';
import 'package:flutter/services.dart';

/// Les citations livrées avec l'appli, en lecture seule.
class QuoteRepository {
  QuoteRepository({AssetBundle? bundle, DateTime Function()? now})
    : _bundle = bundle ?? rootBundle,
      _now = now ?? DateTime.now;

  static const String quotesPath = 'assets/data/quotes.json';

  final AssetBundle _bundle;
  final DateTime Function() _now;
  List<Quote>? _quotes;

  Future<List<Quote>> getAll() async => _quotes ??= await _read();

  /// Celle du jour, la même pour tout le monde : une par date du calendrier,
  /// dans l'ordre du fichier, puis on recommence. Null s'il n'y en a aucune.
  Future<Quote?> getToday() async {
    final quotes = await getAll();
    if (quotes.isEmpty) return null;
    final today = _now();
    // En UTC, où chaque jour dure 24 h, même au changement d'heure.
    final day = DateTime.utc(today.year, today.month, today.day);
    return quotes[day.difference(DateTime.utc(2026)).inDays % quotes.length];
  }

  Future<List<Quote>> _read() async {
    // Pas `loadString` : il garde aussi en mémoire une lecture ratée.
    final data = await _bundle.load(quotesPath);
    final json = jsonDecode(utf8.decode(Uint8List.sublistView(data))) as List;
    return List.unmodifiable([
      for (final quote in json) Quote.fromMap(quote as Map<String, dynamic>),
    ]);
  }
}
