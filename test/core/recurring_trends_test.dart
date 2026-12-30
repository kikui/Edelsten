import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/recurring_trends.dart';
import 'package:flutter_test/flutter_test.dart';

StoneTrends _stone(
  String id,
  Map<FeelingWord, int> words, [
  Map<Chakra, int> chakras = const {},
]) => StoneTrends(stoneId: id, people: 20, words: words, chakras: chakras);

RecurringTrends _of(List<StoneTrends> stones, {List<String>? favorites}) =>
    RecurringTrends.of(
      favorites ?? [for (final stone in stones) stone.stoneId],
      {for (final stone in stones) stone.stoneId: stone},
    );

List<(FeelingWord, int)> _words(RecurringTrends recurring) => [
  for (final word in recurring.words) (word.name, word.stones),
];

void main() {
  test('compte les pierres, pas les personnes, et seulement les favoris', () {
    final recurring = _of(
      [
        _stone('a', {FeelingWord.joie: 15, FeelingWord.calme: 2}),
        _stone('b', {FeelingWord.calme: 2}),
        _stone('c', {FeelingWord.calme: 2, FeelingWord.courage: 9}),
        _stone('autre', {FeelingWord.courage: 9}),
      ],
      favorites: ['a', 'b', 'c', 'sans ressenti'],
    );
    expect(_words(recurring), [(FeelingWord.calme, 3)]);
  });

  test('ne retient d’une pierre que ce que sa fiche montre', () {
    final four = {
      FeelingWord.calme: 9,
      FeelingWord.energie: 8,
      FeelingWord.courage: 7,
      FeelingWord.sommeil: 6,
    };
    final recurring = _of([
      _stone('a', four),
      _stone('b', {FeelingWord.sommeil: 5, FeelingWord.joie: 1}),
      _stone('c', {FeelingWord.joie: 1}),
    ]);
    // « sommeil » est quatrième sur la première, « joie » le fait d'une seule
    // personne : ni l'un ni l'autre ne revient.
    expect(recurring.isEmpty, isTrue);
  });

  test(
    'trois au plus : le plus de pierres, puis de personnes, puis l’ordre',
    () {
      final recurring = _of([
        _stone('a', {FeelingWord.joie: 3, FeelingWord.courage: 3}),
        _stone('b', {FeelingWord.joie: 3, FeelingWord.courage: 3}),
        _stone('c', {FeelingWord.joie: 2, FeelingWord.confiance: 9}),
        _stone('d', {FeelingWord.confiance: 9, FeelingWord.calme: 2}),
        _stone('e', {FeelingWord.calme: 2, FeelingWord.energie: 3}),
        _stone('f', {FeelingWord.energie: 3}),
      ]);
      expect(_words(recurring), [
        (FeelingWord.joie, 3),
        (FeelingWord.confiance, 2),
        // À six personnes comme « courage », qu'elle précède dans la liste.
        (FeelingWord.energie, 2),
      ]);
    },
  );

  test('les chakras, comptés à part', () {
    final recurring = _of([
      _stone('a', {FeelingWord.calme: 2}, {Chakra.coeur: 2, Chakra.gorge: 1}),
      _stone('b', {FeelingWord.joie: 2}, {Chakra.coeur: 4, Chakra.gorge: 5}),
    ]);
    expect(recurring.words, isEmpty);
    expect(
      [for (final chakra in recurring.chakras) (chakra.name, chakra.stones)],
      [(Chakra.coeur, 2)],
    );
    expect(recurring.isEmpty, isFalse);
  });
}
