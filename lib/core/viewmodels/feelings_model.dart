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

  Future<void> load(String stoneId) async {
    _stoneId = stoneId;
    failed = false;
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
    notifyListeners();
    await _loadTrends();
    try {
      await _userRepo.savePseudo(pseudo);
    } catch (_) {
      // Le ressenti est publié, seul le pseudo sera à retaper.
    }
    return true;
  }
}
