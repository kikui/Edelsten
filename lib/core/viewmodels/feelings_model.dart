import 'package:edelsten/core/close_stones.dart';
import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';

/// Les ressentis d'une pierre. Les actions rendent faux en cas d'échec, après
/// avoir remis l'écran dans l'état d'avant.
class FeelingsModel extends BaseModel {
  final FeelingRepository _feelingRepo = locator<FeelingRepository>();
  final StoneRepository _stoneRepo = locator<StoneRepository>();
  final UserRepository _userRepo = locator<UserRepository>();
  final Set<String> _voting = {};

  String _stoneId = '';
  String get stoneId => _stoneId;

  /// Le mien d'abord, puis les plus partagés, puis les plus récents.
  List<Feeling> feelings = const [];
  bool failed = false;

  /// Null si elles sont illisibles : les ressentis se lisent sans elles.
  StoneTrends? trends;

  /// Les pierres au ressenti proche, d'après les mêmes tendances : elles
  /// arrivent pour toutes les pierres d'un coup, rien de plus n'est lu.
  List<CloseStone> close = const [];
  int _trendReads = 0;

  /// Le dernier pseudo utilisé, proposé pour le prochain ressenti.
  String pseudo = '';

  bool get isSample => _feelingRepo.isSample;

  bool get hasMine => feelings.any((feeling) => feeling.mine);

  bool has(Feeling feeling) => feelings.any((other) => other.id == feeling.id);

  Future<void> load(String stoneId) async {
    _stoneId = stoneId;
    failed = false;
    setState(ViewState.busy);
    try {
      feelings = _ordered(await _feelingRepo.getFeelings(stoneId));
    } catch (_) {
      failed = true;
    }
    trends = null;
    close = const [];
    await _loadTrends();
    try {
      pseudo = await _userRepo.getPseudo();
    } catch (_) {
      // Il sera à retaper.
    }
    setState(ViewState.idle);
  }

  /// Seule la dernière lecture lancée compte ; ratée, elle ne change rien.
  Future<void> _loadTrends() async {
    final read = ++_trendReads;
    try {
      final all = await _feelingRepo.getTrends();
      // Le catalogue livré, déjà en mémoire.
      final stones = await _stoneRepo.getAllStones();
      if (read != _trendReads) return;
      trends = all[_stoneId];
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
      published = await _feelingRepo.publish(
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

  Future<bool> delete(Feeling feeling) async {
    try {
      await _feelingRepo.delete(feeling);
    } catch (_) {
      return false;
    }
    _remove(feeling);
    await _loadTrends();
    return true;
  }

  /// Signalé, il disparaît tout de suite de mon écran.
  Future<bool> report(Feeling feeling) async {
    try {
      await _feelingRepo.report(feeling);
    } catch (_) {
      return false;
    }
    _remove(feeling);
    return true;
  }

  /// Visible tout de suite, sans changer l'ordre sous le doigt. Un ressenti
  /// disparu entre-temps quitte l'écran ([has]).
  Future<bool> toggleVote(Feeling feeling) async {
    // Un vote à la fois par ressenti : le second partirait d'un compte faux.
    if (feeling.mine || !_voting.add(feeling.id)) return true;
    final voted = !feeling.voted;
    _replace(feeling.withVote(voted));
    try {
      await _feelingRepo.setVote(feeling, voted: voted);
      await _loadTrends();
      return true;
    } on GoneException {
      _remove(feeling);
      return false;
    } catch (_) {
      _replace(feeling);
      return false;
    } finally {
      _voting.remove(feeling.id);
    }
  }

  void _remove(Feeling feeling) {
    feelings = [
      for (final other in feelings)
        if (other.id != feeling.id) other,
    ];
    notifyListeners();
  }

  void _replace(Feeling feeling) {
    feelings = [
      for (final other in feelings) other.id == feeling.id ? feeling : other,
    ];
    notifyListeners();
  }
}
