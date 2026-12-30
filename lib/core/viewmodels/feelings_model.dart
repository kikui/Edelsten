import 'package:edelsten/core/close_stones.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/feeling_list_model.dart';
import 'package:edelsten/locator.dart';

/// Les ressentis d'une pierre, le mien d'abord, puis les plus partagés, puis
/// les plus récents.
class FeelingsModel extends FeelingListModel {
  final StoneRepository _stoneRepo = locator<StoneRepository>();
  final UserRepository _userRepo = locator<UserRepository>();

  String _stoneId = '';
  String get stoneId => _stoneId;

  bool failed = false;

  /// Celles de toutes les pierres, lues d'un coup : null si elles sont
  /// illisibles, les ressentis se lisant sans elles.
  Map<String, StoneTrends>? allTrends;

  /// Celles de cette pierre, ou null si on n'en sait rien.
  StoneTrends? get trends => allTrends?[_stoneId];

  /// Les pierres au ressenti proche, d'après les mêmes tendances : elles
  /// arrivent pour toutes les pierres d'un coup, rien de plus n'est lu.
  List<CloseStone> close = const [];
  int _trendReads = 0;

  /// Le dernier pseudo utilisé, proposé pour le prochain ressenti.
  String pseudo = '';

  bool get hasMine => feelings.any((feeling) => feeling.mine);

  /// Le mot dont on ne veut lire que les ressentis, ou null.
  FeelingWord? word;

  /// De même pour un chakra. Jamais en même temps que [word].
  Chakra? chakra;

  Enum? get _about => word ?? chakra;

  bool get isFiltered => _about != null;

  /// Parmi [feelings], donc sans rien lire de plus : ceux qui parlent de [word]
  /// ou de [chakra], tous sans choix. La fiche ne lit pas tous les ressentis
  /// d'emblée : une tendance peut n'en avoir aucun ici avant [readMore].
  List<Feeling> get shown => [
    for (final feeling in feelings)
      if (feeling.isAbout(_about)) feeling,
  ];

  /// S'il peut en rester à lire, parmi ceux qui parlent de ce qui est choisi.
  bool get mayHaveMore => feelingRepo.mayHaveMore(_stoneId, about: _about);

  bool readingMore = false;

  /// Vrai dès qu'on a demandé la suite : l'écran dit alors quand c'est fini.
  bool hasReadMore = false;
  int _loads = 0;

  /// Lit la page suivante de ce qui est choisi, et la met à la suite : rien ne
  /// bouge au-dessus. Faux si elle est illisible.
  Future<bool> readMore() async {
    // Une page à la fois : un double appui en lirait deux.
    if (readingMore) return true;
    readingMore = true;
    notifyListeners();
    final load = _loads;
    try {
      final more = await feelingRepo.getMore(_stoneId, about: _about);
      if (load == _loads) {
        feelings = [...feelings, ...more.where((feeling) => !has(feeling))];
        hasReadMore = true;
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      readingMore = false;
      notifyListeners();
    }
  }

  /// Choisit [value] ; le choisir de nouveau l'enlève.
  void toggle(FeelingWord value) {
    word = word == value ? null : value;
    chakra = null;
    notifyListeners();
  }

  /// De même pour un chakra.
  void toggleChakra(Chakra value) {
    chakra = chakra == value ? null : value;
    word = null;
    notifyListeners();
  }

  void showAll() {
    word = null;
    chakra = null;
    notifyListeners();
  }

  Future<void> load(String stoneId) async {
    _stoneId = stoneId;
    word = null;
    chakra = null;
    failed = false;
    hasReadMore = false;
    _loads++;
    setState(ViewState.busy);
    try {
      feelings = _ordered(await feelingRepo.getFeelings(stoneId));
    } catch (_) {
      failed = true;
    }
    allTrends = null;
    close = const [];
    await _loadTrends();
    try {
      pseudo = await _userRepo.getPseudo();
    } catch (_) {
      // Il sera à retaper.
    }
    setState(ViewState.idle);
  }

  @override
  Future<void> onCounted() => _loadTrends();

  /// Seule la dernière lecture lancée compte ; ratée, elle ne change rien.
  Future<void> _loadTrends() async {
    final read = ++_trendReads;
    try {
      final all = await feelingRepo.getTrends();
      // Le catalogue livré, déjà en mémoire.
      final stones = await _stoneRepo.getAllStones();
      if (read != _trendReads) return;
      allTrends = all;
      close = closeStones(_stoneId, stones, all);
      notifyListeners();
    } catch (_) {
      // Les tendances d'avant restent affichées.
    }
  }

  static List<Feeling> _ordered(List<Feeling> feelings) =>
      [...feelings]..sort((a, b) {
        if (a.mine != b.mine) return a.mine ? -1 : 1;
        final byVotes = b.votes.compareTo(a.votes);
        return byVotes != 0 ? byVotes : b.date.compareTo(a.date);
      });

  Future<bool> publish({
    required String author,
    required Set<FeelingWord> words,
    Set<Chakra> chakras = const {},
    required String text,
  }) async {
    final Feeling published;
    try {
      published = await feelingRepo.publish(
        stoneId: _stoneId,
        author: author.trim(),
        words: words,
        chakras: chakras,
        text: text.trim(),
      );
    } catch (_) {
      return false;
    }
    feelings = [published, ...feelings.where((feeling) => !feeling.mine)];
    pseudo = published.author;
    // Celui que je viens d'écrire doit se voir, quels que soient ses mots.
    showAll();
    await _loadTrends();
    try {
      await _userRepo.savePseudo(pseudo);
    } catch (_) {
      // Le ressenti est publié, seul le pseudo sera à retaper.
    }
    return true;
  }
}
