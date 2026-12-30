import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/chakra.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/models/feeling_word.dart';
import 'package:edelsten/core/models/stone_trends.dart';

/// Les ressentis de la communauté et mes votes. Les écrans ne connaissent que
/// ce contrat : la communauté d'exemple se remplace dans `setupLocator`.
///
/// Toute méthode échoue par une exception, sans rien changer.
abstract interface class FeelingRepository {
  /// Vrai si la communauté est inventée : les écrans doivent le dire.
  bool get isSample;

  /// Les premiers ressentis d'une pierre, dans un ordre quelconque : les
  /// [mostVoted] plus votés, les [mostRecent] derniers et le mien. Sans ceux que
  /// j'ai signalés ni ceux que les signalements ont masqués (sauf le mien).
  Future<List<Feeling>> getFeelings(String stoneId);

  static const int mostVoted = 20;

  /// Sans eux, un nouveau ne serait jamais vu sur une pierre très commentée.
  static const int mostRecent = 10;

  /// D'autres, que ni [getFeelings] ni cette méthode n'ont encore rendus depuis
  /// la dernière ouverture de la pierre, les plus votés d'abord : [page] au plus.
  /// Avec [about], un mot ou un chakra, seulement ceux qui en parlent. Aucun :
  /// il n'en reste pas.
  Future<List<Feeling>> getMore(String stoneId, {Enum? about});

  static const int page = 10;

  /// Faux quand on sait, sans rien lire, que [getMore] n'aurait rien à rendre.
  bool mayHaveMore(String stoneId, {Enum? about});

  /// Ceux que j'ai écrits et ceux que j'ai votés « pareil pour moi », sur toutes
  /// les pierres, dans un ordre quelconque. Tout ce qui me fait compter dans les
  /// tendances y est, même un vote dont le ressenti ne se montre plus
  /// ([Feeling.gone]).
  Future<List<Feeling>> getMine();

  /// Les derniers écrits, toutes pierres confondues, le mien compris : les plus
  /// récents d'abord, [maxLatest] au plus. Sans ceux que j'ai signalés, qui
  /// peuvent donc y laisser un vide, ni ceux que les signalements ont masqués.
  Future<List<Feeling>> getLatest();

  static const int maxLatest = 6;

  /// Les tendances de toutes les pierres qui ont un ressenti, par identifiant
  /// de pierre, mes ressentis et mes votes compris. Une personne ne doit y
  /// compter qu'une fois par pierre. Un ressenti masqué y compte encore : ses
  /// mots et ses chakras viennent de listes communes, seul son texte gênait.
  Future<Map<String, StoneTrends>> getTrends();

  /// Les dernières que [getTrends] a lues, sans rien lire ; null s'il n'y en a pas
  /// de bonnes à reprendre.
  Map<String, StoneTrends>? get knownTrends;

  /// Publie mon ressenti sur une pierre, à la place du précédent s'il existe.
  Future<Feeling> publish({
    required String stoneId,
    required String author,
    required Set<FeelingWord> words,
    Set<Chakra> chakras = const {},
    String text = '',
  });

  /// Supprime un ressenti que j'ai écrit.
  Future<void> delete(Feeling feeling);

  /// Ajoute ou retire mon « pareil pour moi » sur le ressenti d'un autre.
  /// Échoue par une [GoneException] s'il a disparu et que je l'ajoute.
  Future<void> setVote(Feeling feeling, {required bool voted});

  /// Signale le ressenti d'un autre, une fois par personne et sans retour : je
  /// ne le vois plus, et après [Feeling.maxReports] personnes, plus personne.
  Future<void> report(Feeling feeling);
}
