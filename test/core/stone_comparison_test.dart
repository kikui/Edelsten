import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/stone_comparison.dart';
import 'package:flutter_test/flutter_test.dart';

Stone stone(String id, String hardness) =>
    Stone(id: id, title: id, hardness: hardness);

void main() {
  test('en commun : dans l\'ordre de la première, sans répétition', () {
    expect(inCommon(['b', 'a', 'c', 'a'], ['a', 'b', 'd']), ['b', 'a']);
    expect(inCommon(['a'], <String>[]), isEmpty);
    expect(inCommon(<String>[], ['a']), isEmpty);
  });

  test('la plus dure, quel que soit l\'ordre', () {
    final ruby = stone('ruby', '9');
    final emerald = stone('emerald', '7,5 à 8');
    expect(harderOf(ruby, emerald), ruby);
    expect(harderOf(emerald, ruby), ruby);
  });

  test('des duretés égales, qui se touchent ou inconnues : aucune', () {
    expect(harderOf(stone('a', '7'), stone('b', '7')), isNull);
    expect(harderOf(stone('a', '7'), stone('b', '6,5 à 7')), isNull);
    expect(harderOf(stone('a', '7 à 8'), stone('b', '7,5')), isNull);
    expect(harderOf(stone('a', '7'), stone('b', '')), isNull);
    expect(harderOf(stone('a', ''), stone('b', '7')), isNull);
  });
}
