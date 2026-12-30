import 'package:edelsten/core/models/chakra.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/models/feeling_word.dart';

/// Un mot choisi pour une pierre, et combien de personnes s'y retrouvent.
typedef WordTrend = ({FeelingWord word, int people});

/// Un chakra cité pour une pierre, et par combien de personnes.
typedef ChakraTrend = ({Chakra chakra, int people});

/// Ce que la communauté ressent avec une pierre, compté en personnes : dire
/// son ressenti ou voter « pareil pour moi » compte pour les mêmes mots et les
/// mêmes chakras.
class StoneTrends {
  StoneTrends({
    required this.stoneId,
    required this.people,
    required Map<FeelingWord, int> words,
    Map<Chakra, int> chakras = const {},
  }) : words = [
         for (final (word, people) in _ranked(words))
           (word: word, people: people),
       ],
       chakras = [
         for (final (chakra, people) in _ranked(chakras))
           (chakra: chakra, people: people),
       ];

  /// Compte les [feelings] d'une pierre. Je compte pour une personne, même en
  /// ayant écrit et voté plusieurs fois. Des autres votants on ne connaît que
  /// le nombre : chacun est supposé n'avoir voté qu'une fois sur la pierre.
  factory StoneTrends.count(String stoneId, Iterable<Feeling> feelings) =>
      StoneTrends(
        stoneId: stoneId,
        people:
            feelings.fold(0, (sum, feeling) => sum + _others(feeling)) +
            (feelings.any(_isMine) ? 1 : 0),
        words: _count(feelings, (feeling) => feeling.words),
        chakras: _count(feelings, (feeling) => feeling.chakras),
      );

  static bool _isMine(Feeling feeling) => feeling.mine || feeling.voted;

  /// L'auteur et ses votants, sans moi.
  static int _others(Feeling feeling) =>
      feeling.votes + 1 - (_isMine(feeling) ? 1 : 0);

  static Map<T, int> _count<T>(
    Iterable<Feeling> feelings,
    List<T> Function(Feeling) said,
  ) {
    final counts = <T, int>{};
    for (final feeling in feelings) {
      for (final name in said(feeling)) {
        counts[name] = (counts[name] ?? 0) + _others(feeling);
      }
    }
    for (final name in {...feelings.where(_isMine).expand(said)}) {
      counts[name] = counts[name]! + 1;
    }
    return counts;
  }

  /// Le plus partagé d'abord ; à égalité, l'ordre de la liste.
  static List<(T, int)> _ranked<T extends Enum>(Map<T, int> counts) =>
      [
        for (final MapEntry(:key, :value) in counts.entries)
          if (value > 0) (key, value),
      ]..sort((a, b) {
        final byPeople = b.$2.compareTo(a.$2);
        return byPeople != 0 ? byPeople : a.$1.index.compareTo(b.$1.index);
      });

  /// Combien de tendances une fiche montre, de chaque sorte.
  static const int shown = 3;

  final String stoneId;

  /// Combien de personnes ont donné leur avis sur la pierre.
  final int people;

  /// Tous les mots choisis, le plus partagé d'abord.
  final List<WordTrend> words;

  /// Tous les chakras cités, le plus partagé d'abord. Facultatifs : les autres
  /// personnes n'ont pas dit non, elles n'en ont pas parlé.
  final List<ChakraTrend> chakras;

  /// Ce que [word] compte sur la pierre, ou null si personne ne l'a choisi.
  WordTrend? of(FeelingWord word) =>
      words.where((trend) => trend.word == word).firstOrNull;

  /// De même pour [chakra].
  ChakraTrend? ofChakra(Chakra chakra) =>
      chakras.where((trend) => trend.chakra == chakra).firstOrNull;

  /// Les tendances : un mot choisi par une seule personne n'en est pas une.
  Iterable<WordTrend> get shared => words.where((trend) => trend.people > 1);

  /// De même pour les chakras.
  Iterable<ChakraTrend> get sharedChakras =>
      chakras.where((trend) => trend.people > 1);
}
