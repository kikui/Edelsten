import 'dart:math';

import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/models/feeling_word.dart';

/// Un mot choisi pour une pierre, et combien de personnes s'y retrouvent.
typedef WordTrend = ({FeelingWord word, int people});

/// Ce que la communauté ressent avec une pierre, compté en personnes : dire
/// son ressenti ou voter « pareil pour moi » compte pour les mêmes mots.
class StoneTrends {
  StoneTrends({
    required this.stoneId,
    required this.people,
    required Map<FeelingWord, int> words,
  }) : words =
           [
             for (final word in FeelingWord.values)
               if ((words[word] ?? 0) > 0) (word: word, people: words[word]!),
           ]..sort((a, b) {
             final byPeople = b.people.compareTo(a.people);
             return byPeople != 0
                 ? byPeople
                 : a.word.index.compareTo(b.word.index);
           });

  /// Compte les [feelings] d'une pierre. Je compte pour une personne, même en
  /// ayant écrit et voté plusieurs fois. Des autres votants on ne connaît que
  /// le nombre : chacun est supposé n'avoir voté qu'une fois sur la pierre.
  factory StoneTrends.count(String stoneId, Iterable<Feeling> feelings) {
    final words = <FeelingWord, int>{};
    final myWords = <FeelingWord>{};
    var people = 0;
    for (final feeling in feelings) {
      final involved = feeling.mine || feeling.voted;
      if (involved) myWords.addAll(feeling.words);
      // L'auteur et ses votants, sans moi.
      final others = feeling.votes + 1 - (involved ? 1 : 0);
      people += others;
      for (final word in feeling.words) {
        words[word] = (words[word] ?? 0) + others;
      }
    }
    for (final word in myWords) {
      words[word] = (words[word] ?? 0) + 1;
    }
    return StoneTrends(
      stoneId: stoneId,
      people: people + min(1, myWords.length),
      words: words,
    );
  }

  final String stoneId;

  /// Combien de personnes ont donné leur avis sur la pierre.
  final int people;

  /// Tous les mots choisis, le plus partagé d'abord.
  final List<WordTrend> words;

  /// Ce que [word] compte sur la pierre, ou null si personne ne l'a choisi.
  WordTrend? of(FeelingWord word) =>
      words.where((trend) => trend.word == word).firstOrNull;

  /// Les tendances : un mot choisi par une seule personne n'en est pas une.
  Iterable<WordTrend> get shared => words.where((trend) => trend.people > 1);
}
