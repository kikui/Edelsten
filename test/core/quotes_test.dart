import 'package:edelsten/core/repositories/quote_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_data.dart';

/// Latin et ponctuation courante, comme dans le catalogue.
final _printable = RegExp(r'^[\u0020-\u017F‘’“”–—…]+$');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('la phrase du jour', () {
    late DateTime now;
    late FakeBundle bundle;
    late QuoteRepository repository;

    setUp(() {
      now = DateTime(2026, 12, 29, 8);
      bundle = FakeBundle(sampleQuotes(['A', 'B', 'C']));
      repository = QuoteRepository(bundle: bundle, now: () => now);
    });

    Future<String> today() async => (await repository.getToday())!.text;

    test('la même toute la journée, une autre le lendemain', () async {
      final first = await today();
      now = DateTime(2026, 12, 29, 23, 59);
      expect(await today(), first);
      now = DateTime(2026, 12, 30);
      expect(await today(), isNot(first));
      expect(bundle.reads, 1);
    });

    test('toutes passent, dans l\'ordre, avant de recommencer', () async {
      // De part et d'autre du 1er janvier 2026, et au changement d'heure.
      for (final start in [DateTime(2025, 12, 30), DateTime(2027, 3, 27)]) {
        final seen = <String>[];
        for (var i = 0; i < 6; i++) {
          now = DateTime(start.year, start.month, start.day + i);
          seen.add(await today());
        }
        expect('ABCABCABC', contains(seen.join()));
      }
    });

    test('aucune citation, ou un fichier illisible puis réparé', () async {
      bundle.json = '[]';
      expect(await repository.getToday(), isNull);

      bundle.json = null;
      repository = QuoteRepository(bundle: bundle, now: () => now);
      await expectLater(repository.getToday(), throwsStateError);
      bundle.json = sampleQuotes(['A']);
      expect(await today(), 'A');
    });
  });

  /// Contrôle le vrai fichier livré : à faire passer après chaque ajout.
  test('les citations livrées sont complètes, courtes et sourcées', () async {
    final quotes = await QuoteRepository().getAll();
    expect(quotes.length, greaterThan(31));
    expect(quotes.map((quote) => quote.text).toSet(), hasLength(quotes.length));
    for (final (index, quote) in quotes.indexed) {
      for (final text in [quote.text, quote.author, quote.work]) {
        expect(text, matches(_printable), reason: quote.text);
        expect(text, text.trim(), reason: quote.text);
      }
      expect(quote.text.length, lessThanOrEqualTo(200), reason: quote.text);
      final url = Uri.parse(quote.url);
      expect(url.scheme, 'https', reason: quote.text);
      expect(url.host, 'fr.wikisource.org', reason: quote.text);
      // La version de la page qui a été lue, pas celle du jour.
      expect(int.tryParse(url.queryParameters['oldid'] ?? ''), isNotNull);
      final next = quotes[(index + 1) % quotes.length];
      expect(next.author, isNot(quote.author), reason: quote.text);
    }
  });
}
