import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_data.dart';
import '../support/sample_feelings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => locator.reset());

  SampleFeelingRepository repository() =>
      SampleFeelingRepository(bundle: FakeBundle(sampleFeelings));

  group('SampleFeelingRepository', () {
    test('30 d\'abord, les autres par 10, ou ceux d\'une tendance', () async {
      final feelings = SampleFeelingRepository(bundle: FakeBundle(sampleMany));
      Future<List<String>> more([Enum? about]) async => [
        for (final feeling in await feelings.getMore('ruby', about: about))
          feeling.author,
      ];
      expect(feelings.mayHaveMore('ruby'), isFalse);
      expect(await feelings.getFeelings('ruby'), hasLength(30));
      expect(feelings.mayHaveMore('ruby'), isTrue);
      expect(await more(FeelingWord.sommeil), ['R20', 'R12']);
      expect(feelings.mayHaveMore('ruby', about: FeelingWord.sommeil), isFalse);
      expect(await more(Chakra.coeur), ['R15']);
      expect(await more(), [
        for (final i in [24, 23, 22, 21, 19, 18, 17, 16, 14, 13]) 'R$i',
      ]);
      expect(await more(), ['R11', 'R10']);
      expect(feelings.mayHaveMore('ruby'), isFalse);
      expect(await more(), isEmpty);
    });

    setUp(useMemoryStore);

    test('un ressenti publié remplace le précédent et reste', () async {
      final first = repository();
      expect(await first.getFeelings('quartz'), isEmpty);
      await first.publish(
        stoneId: 'quartz',
        author: 'Essai',
        words: {FeelingWord.joie},
      );
      await first.publish(
        stoneId: 'quartz',
        author: 'Essai',
        words: {FeelingWord.sommeil, FeelingWord.calme},
        chakras: {Chakra.gorge, Chakra.racine},
        text: 'Une « nuit » calme',
      );

      final reopened = repository();
      final mine = (await reopened.getFeelings('quartz')).single;
      expect(mine.mine, isTrue);
      expect(mine.author, 'Essai');
      expect(mine.words, [FeelingWord.calme, FeelingWord.sommeil]);
      expect(mine.chakras, [Chakra.racine, Chakra.gorge]);
      expect(mine.text, 'Une « nuit » calme');
      expect(await reopened.getFeelings('ruby'), hasLength(2));

      await reopened.delete(mine);
      expect(await repository().getFeelings('quartz'), isEmpty);
    });

    test('sans mot, rien n\'est publié', () async {
      final feelings = repository();
      await expectLater(
        feelings.publish(stoneId: 'quartz', author: 'Essai', words: {}),
        throwsArgumentError,
      );
      expect(await feelings.getFeelings('quartz'), isEmpty);
    });

    test('un vote compte une fois, se retire, et reste', () async {
      Future<int> votes() async =>
          (await repository().getFeelings('ruby')).first.votes;
      final feelings = repository();
      final all = await feelings.getFeelings('ruby');
      // Deux votes lancés ensemble : aucun n'efface l'autre.
      await Future.wait([
        for (final feeling in all) feelings.setVote(feeling, voted: true),
      ]);
      await feelings.setVote(all.first, voted: true);
      expect(await votes(), all.first.votes + 1);
      expect(
        (await repository().getFeelings('ruby')).every((f) => f.voted),
        isTrue,
      );
      await feelings.setVote(all.first, voted: false);
      expect(await votes(), all.first.votes);
    });

    test(
      'un ressenti signalé ne m\'est plus montré, et compte encore',
      () async {
        final first = repository();
        final before = (await first.getTrends())['ruby']!.people;
        final [reported, other] = await first.getFeelings('ruby');
        await first.report(reported);
        for (final feelings in [first, repository()]) {
          expect((await feelings.getFeelings('ruby')).single.id, other.id);
          expect((await feelings.getTrends())['ruby']!.people, before);
        }
        final mine = await first.publish(
          stoneId: 'ruby',
          author: 'Essai',
          words: {FeelingWord.joie},
        );
        await expectLater(first.report(mine), throwsStateError);
      },
    );

    test('mes ressentis et mes votes, sur toutes les pierres', () async {
      final feelings = repository();
      expect(await feelings.getMine(), isEmpty);
      final [first, second] = await feelings.getFeelings('ruby');
      await feelings.setVote(first, voted: true);
      await feelings.setVote(second, voted: true);
      await feelings.report(second);
      await feelings.publish(
        stoneId: 'quartz',
        author: 'Essai',
        words: {FeelingWord.joie},
      );

      final [mine, voted, gone] = await repository().getMine();
      expect((mine.stoneId, mine.mine), ('quartz', true));
      expect((voted.id, voted.voted, voted.gone), (first.id, true, false));
      expect((gone.id, gone.gone, gone.text), (second.id, true, ''));
      expect(gone.words, second.words);
      await feelings.setVote(gone, voted: false);
      expect(await repository().getMine(), hasLength(2));
    });

    test('les derniers, sur toutes les pierres, sans les signalés', () async {
      final feelings = repository();
      Future<List<String>> latest() async => [
        for (final feeling in await feelings.getLatest()) feeling.author,
      ];
      expect(await latest(), ['Peu', 'Beaucoup']);
      final [_, second] = await feelings.getLatest();
      await feelings.setVote(second, voted: true);
      final voted = (await feelings.getLatest()).last;
      expect((voted.voted, voted.votes), (true, 8));
      await feelings.report(voted);
      expect(await latest(), ['Peu']);
      for (final stoneId in ['a', 'b', 'c', 'd', 'e', 'f', 'g']) {
        await feelings.publish(
          stoneId: stoneId,
          author: 'Moi',
          words: {FeelingWord.joie},
        );
      }
      expect(await latest(), List.filled(6, 'Moi'));
    });

    test('des ressentis illisibles ne sont jamais écrasés', () async {
      final store = SharedPreferencesAsync();
      await store.setString(SampleFeelingRepository.mineKey, 'abîmé');
      final feelings = repository();
      await expectLater(feelings.getFeelings('ruby'), throwsFormatException);
      await expectLater(
        feelings.publish(
          stoneId: 'ruby',
          author: 'Essai',
          words: {FeelingWord.joie},
        ),
        throwsFormatException,
      );
      expect(await store.getString(SampleFeelingRepository.mineKey), 'abîmé');

      // Réparé : le même dépôt relit, sans relancer l'appli.
      await store.setString(SampleFeelingRepository.mineKey, '{}');
      expect(await feelings.getFeelings('ruby'), hasLength(2));
    });
  });

  group('FeelingsModel', () {
    late FlakyFeelings feelings;

    setUp(() {
      useMemoryStore();
      feelings = FlakyFeelings(repository());
      setupLocator(feelingRepository: feelings);
    });

    test('le mien d\'abord, puis les plus partagés', () async {
      final model = FeelingsModel();
      await model.load('ruby');
      expect(model.feelings.map((f) => f.author), ['Beaucoup', 'Peu']);
      expect(model.hasMine, isFalse);
      expect(
        await model.publish(
          author: '  Essai ',
          words: {FeelingWord.courage},
          text: ' ',
        ),
        isTrue,
      );
      final again = FeelingsModel();
      await again.load('ruby');
      expect(again.feelings.map((f) => f.author), ['Essai', 'Beaucoup', 'Peu']);
      expect(again.feelings.first.text, isEmpty);
      expect(again.pseudo, 'Essai');
    });

    test('un échec remet tout comme avant', () async {
      final model = FeelingsModel();
      await model.load('ruby');
      feelings.working = false;
      final before = model.feelings.first;
      final vote = model.toggleVote(before);
      expect(model.feelings.first.votes, before.votes + 1);
      expect(await vote, isFalse);
      expect(model.feelings.first.votes, before.votes);
      expect(
        await model.publish(
          author: 'Essai',
          words: {FeelingWord.joie},
          text: '',
        ),
        isFalse,
      );
      expect(model.hasMine, isFalse);
      await model.load('ruby');
      expect(model.failed, isTrue);
    });

    test('deux appuis rapides ne comptent qu\'un vote', () async {
      final model = FeelingsModel();
      await model.load('ruby');
      final before = model.feelings.first;
      await Future.wait([model.toggleVote(before), model.toggleVote(before)]);
      expect(model.feelings.first.votes, before.votes + 1);
      expect(
        (await feelings.getFeelings('ruby'))
            .singleWhere((f) => f.id == before.id)
            .voted,
        isTrue,
      );
    });

    test('un mot ou un chakra, parmi ceux déjà lus', () async {
      await locator.reset();
      feelings = FlakyFeelings(
        SampleFeelingRepository(bundle: FakeBundle(sampleChakras)),
      );
      setupLocator(feelingRepository: feelings);
      final model = FeelingsModel();
      Iterable<String> shown() => model.shown.map((f) => f.author);
      await model.load('ruby');
      expect(shown(), ['Beaucoup', 'Peu']);
      final reads = (feelings.feelingReads, feelings.trendReads);

      model.toggle(FeelingWord.joie);
      expect(shown(), ['Peu']);
      model.toggleChakra(Chakra.coeur);
      expect(model.word, isNull);
      expect(shown(), ['Beaucoup']);
      model.toggle(FeelingWord.calme);
      expect(model.chakra, isNull);
      expect(shown(), isEmpty);
      model.toggle(FeelingWord.calme);
      expect(model.isFiltered, isFalse);
      model.toggleChakra(Chakra.oeil);
      model.toggleChakra(Chakra.oeil);
      expect(model.isFiltered, isFalse);
      model.toggle(FeelingWord.courage);
      model.showAll();
      expect(shown(), ['Beaucoup', 'Peu']);
      // Le reste de la fiche ne dépend pas du choix.
      expect(model.feelings, hasLength(2));
      expect((feelings.feelingReads, feelings.trendReads), reads);
    });

    test(
      'voter garde le choix, écrire l\'enlève, comme changer de pierre',
      () async {
        final model = FeelingsModel();
        await model.load('ruby');
        model.toggle(FeelingWord.joie);
        await model.toggleVote(model.shown.single);
        expect(model.shown.single.voted, isTrue);
        feelings.working = false;
        await model.publish(
          author: 'Essai',
          words: {FeelingWord.calme},
          text: '',
        );
        expect(model.word, FeelingWord.joie);
        feelings.working = true;
        await model.publish(
          author: 'Essai',
          words: {FeelingWord.calme},
          text: '',
        );
        expect(model.shown.first.mine, isTrue);
        expect(model.shown, hasLength(3));
        model.toggle(FeelingWord.joie);
        await model.load('quartz');
        expect(model.isFiltered, isFalse);
      },
    );
  });

  test('la communauté livrée est complète et lisible', () async {
    useMemoryStore();
    final repository = SampleFeelingRepository();
    expect(repository.isSample, isTrue);
    final used = <FeelingWord>{};
    final chakras = <Chakra>{};
    var count = 0;
    for (final stone in await StoneRepository().getAllStones()) {
      final feelings = await repository.getFeelings(stone.id);
      expect(feelings, isNotEmpty, reason: stone.id);
      expect(
        feelings.map((f) => f.author).toSet(),
        hasLength(feelings.length),
        reason: '${stone.id} : un ressenti par personne',
      );
      for (final feeling in feelings) {
        count++;
        expect(feeling.words, isNotEmpty, reason: feeling.id);
        expect(
          feeling.author.length,
          lessThanOrEqualTo(Feeling.maxAuthorLength),
        );
        expect(feeling.text.length, lessThanOrEqualTo(Feeling.maxTextLength));
        used.addAll(feeling.words);
        chakras.addAll(feeling.chakras);
      }
    }
    expect(used, FeelingWord.values.toSet());
    expect(chakras, Chakra.values.toSet());
    expect(count, greaterThan(100));
  });
}
