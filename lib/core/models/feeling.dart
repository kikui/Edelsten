import 'package:edelsten/core/models/chakra.dart';
import 'package:edelsten/core/models/feeling_word.dart';

/// Ce qu'une personne dit ressentir avec une pierre : un seul par personne et
/// par pierre, pour que les tendances comptent des personnes.
class Feeling {
  const Feeling({
    required this.id,
    required this.stoneId,
    required this.author,
    required this.words,
    required this.date,
    this.chakras = const [],
    this.text = '',
    this.votes = 0,
    this.voted = false,
    this.mine = false,
    this.hidden = false,
  }) : gone = false;

  /// Voté, mais plus à montrer (voir [gone]) : il n'en reste que les mots et
  /// les chakras.
  Feeling.gone({
    required this.id,
    required this.stoneId,
    required this.words,
    this.chakras = const [],
  }) : author = '',
       date = DateTime.fromMillisecondsSinceEpoch(0),
       text = '',
       votes = 1,
       voted = true,
       mine = false,
       hidden = false,
       gone = true;

  static const int maxTextLength = 500;
  static const int maxAuthorLength = 20;

  /// Signalé par autant de personnes différentes, il n'est plus montré.
  static const int maxReports = 3;

  final String id;
  final String stoneId;

  /// Un simple pseudo.
  final String author;

  /// Au moins un, dans l'ordre de [FeelingWord].
  final List<FeelingWord> words;

  /// Ceux sur lesquels la pierre agit pour son auteur, dans l'ordre de
  /// [Chakra]. Facultatif.
  final List<Chakra> chakras;
  final DateTime date;

  /// Facultatif.
  final String text;

  /// Combien de personnes ont dit « pareil pour moi », moi compris.
  final int votes;

  /// Vrai si j'ai voté « pareil pour moi ».
  final bool voted;

  /// Vrai si c'est moi qui l'ai écrit : je peux le supprimer, pas le voter.
  final bool mine;

  /// Vrai si les signalements l'ont masqué : son auteur seul le voit encore.
  final bool hidden;

  /// Vrai si je l'ai voté puis que son auteur l'a supprimé, que je l'ai signalé
  /// ou que les signalements l'ont masqué. Mon vote compte encore et se retire ;
  /// l'auteur, la date et le texte sont vides. Seulement dans `getMine`.
  final bool gone;

  /// S'il parle de [about], un mot ou un chakra ; de tout, sans [about].
  bool isAbout(Enum? about) =>
      about == null || words.contains(about) || chakras.contains(about);

  /// Le même, avec ou sans mon vote.
  Feeling withVote(bool voted) => Feeling(
    id: id,
    stoneId: stoneId,
    author: author,
    words: words,
    chakras: chakras,
    date: date,
    text: text,
    votes: votes + (voted ? 1 : 0) - (this.voted ? 1 : 0),
    voted: voted,
    mine: mine,
    hidden: hidden,
  );
}
