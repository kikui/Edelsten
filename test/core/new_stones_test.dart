import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/new_stones.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2027, 3, 1, 22);

  Stone stone(String title, String added) => Stone.fromMap({
    'id': title.toLowerCase(),
    'title': title,
    'added': added,
  });

  final opening = stone('Agate', '2026-12-29');

  List<String> titles(
    List<Stone> stones, {
    DateTime? on,
    Set<String> asked = const {},
  }) => [
    for (final (:stone, asked: _) in newStones(
      stones,
      today: on ?? today,
      asked: asked,
    ))
      stone.title,
  ];

  test('le catalogue de départ n\'est jamais une nouveauté', () {
    expect(titles([opening], on: DateTime(2026, 12, 29)), isEmpty);
    expect(titles([]), isEmpty);
    expect(titles([const Stone(id: 'x', title: 'Sans date')]), isEmpty);
  });

  test('les plus récentes d\'abord, jusqu\'à soixante jours', () {
    final stones = [
      opening,
      stone('Trop vieille', '2026-12-31'),
      stone('Encore', '2027-01-01'),
      stone('Hier', '2027-02-28'),
      // Ici, on est encore la veille du jour où elle est entrée.
      stone('Demain', '2027-03-02'),
    ];
    expect(titles(stones), ['Demain', 'Hier', 'Encore']);
  });

  test('celles que j\'avais demandées en tête, sans en cacher aucune', () {
    final stones = [
      opening,
      for (var i = 0; i < 8; i++) stone('Demandée $i', '2027-02-01'),
      stone('Séraphinite', '2027-01-15'),
      stone('Autre', '2027-02-28'),
    ];
    expect(titles(stones, asked: {'seraphinite'}).take(2), [
      'Séraphinite',
      'Autre',
    ]);
    final all = {for (var i = 0; i < 8; i++) 'demandee-$i'};
    expect(titles(stones, asked: all), hasLength(8));
    final marks = newStones(stones, today: today, asked: {'seraphinite'});
    expect(marks.map((stone) => stone.asked).where((asked) => asked), [true]);
  });

  test('entrées le même jour, toutes passent à leur tour', () {
    final stones = [
      opening,
      for (var i = 10; i < 30; i++) stone('Pierre $i', '2027-02-20'),
    ];
    final seen = <String>{};
    for (var day = 1; day <= 10; day++) {
      final shown = titles(stones, on: DateTime(2027, 3, day));
      expect(shown.toSet(), hasLength(6));
      seen.addAll(shown);
    }
    expect(seen, hasLength(20));
  });
}
