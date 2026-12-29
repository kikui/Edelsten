import 'dart:convert';
import 'dart:io';

import 'package:edelsten/core/text_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final examples = jsonDecode(
    File('firebase/moderation.examples.json')
        .readAsStringSync()
        .replaceAll('#', '1'),
  ) as Map<String, dynamic>;

  Object? read(String path) => jsonDecode(File(path).readAsStringSync());

  for (final list in ['refused', 'disguised']) {
    for (final MapEntry(key: name, value: texts)
        in (examples[list] as Map<String, dynamic>).entries) {
      test('$list : $name', () {
        for (final text in texts as List) {
          expect(TextProblem.of(text as String)?.name, name, reason: text);
          expect(
            TextProblem.of('Avant, $text, après')?.name,
            name,
            reason: 'au milieu d\'une phrase : $text',
          );
        }
      });
    }
  }

  test('laisse passer les phrases ordinaires', () {
    for (final text in examples['accepted'] as List) {
      expect(TextProblem.of(text as String), isNull, reason: text);
    }
  });

  test('laisse passer toute la communauté d\'exemple', () {
    final sample = read('assets/data/sample_feelings.json') as Map;
    for (final feeling in sample.values.expand((list) => list as List)) {
      for (final field in ['author', 'text']) {
        final text = (feeling as Map)[field] as String? ?? '';
        expect(TextProblem.of(text), isNull, reason: text);
      }
    }
  });

  test('laisse passer les textes du catalogue', () {
    var count = 0;
    void check(Object? value, String? key) {
      switch (value) {
        case final Map<String, dynamic> map:
          for (final MapEntry(:key, :value) in map.entries) {
            if (!{'sources', 'pictures', 'source'}.contains(key)) {
              check(value, key);
            }
          }
        case final List<dynamic> list:
          for (final item in list) {
            check(item, key);
          }
        case final String text:
          count++;
          expect(TextProblem.of(text), isNull, reason: '$key : $text');
      }
    }

    check(read('assets/data/stones.json'), null);
    expect(count, greaterThan(500));
  });

  test('les règles Firestore refusent les mêmes motifs', () {
    final rules = File('firebase/firestore.rules').readAsStringSync();
    for (final problem in TextProblem.values) {
      expect(problem.pattern, isNot(matches(r"['\\]")));
      expect(
        rules,
        contains("!text.matches('(?s).*(${problem.pattern}).*')"),
        reason: problem.name,
      );
    }
  });

  test('un long texte ne bloque pas la frappe', () {
    final watch = Stopwatch()..start();
    for (final piece in ['a ', '0 ', 'con', '. ', '+1 ', 'é-']) {
      TextProblem.of(piece * 250);
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
  });
}
