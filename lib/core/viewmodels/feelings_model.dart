import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';

/// Les ressentis d'une pierre. Les actions rendent faux en cas d'échec, après
/// avoir remis l'écran dans l'état d'avant.
class FeelingsModel extends BaseModel {
  final FeelingRepository _feelingRepo = locator<FeelingRepository>();
  final UserRepository _userRepo = locator<UserRepository>();
  final Set<String> _voting = {};

  String _stoneId = '';

  /// Le mien d'abord, puis les plus partagés, puis les plus récents.
  List<Feeling> feelings = const [];
  bool failed = false;

  /// Le dernier pseudo utilisé, proposé pour le prochain ressenti.
  String pseudo = '';

  bool get isSample => _feelingRepo.isSample;

  bool get hasMine => feelings.any((feeling) => feeling.mine);

  Future<void> load(String stoneId) async {
    _stoneId = stoneId;
    failed = false;
    setState(ViewState.busy);
    try {
      feelings = _ordered(await _feelingRepo.getFeelings(stoneId));
    } catch (_) {
      failed = true;
    }
    try {
      pseudo = await _userRepo.getPseudo();
    } catch (_) {
      // Il sera à retaper.
    }
    setState(ViewState.idle);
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
    required String text,
  }) async {
    final Feeling published;
    try {
      published = await _feelingRepo.publish(
        stoneId: _stoneId,
        author: author.trim(),
        words: words,
        text: text.trim(),
      );
    } catch (_) {
      return false;
    }
    feelings = [published, ...feelings.where((feeling) => !feeling.mine)];
    pseudo = published.author;
    notifyListeners();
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
    feelings = [
      for (final other in feelings)
        if (other.id != feeling.id) other,
    ];
    notifyListeners();
    return true;
  }

  /// Visible tout de suite, sans changer l'ordre sous le doigt.
  Future<bool> toggleVote(Feeling feeling) async {
    // Un vote à la fois par ressenti : le second partirait d'un compte faux.
    if (feeling.mine || !_voting.add(feeling.id)) return true;
    final voted = !feeling.voted;
    _replace(feeling.withVote(voted));
    try {
      await _feelingRepo.setVote(feeling, voted: voted);
      return true;
    } catch (_) {
      _replace(feeling);
      return false;
    } finally {
      _voting.remove(feeling.id);
    }
  }

  void _replace(Feeling feeling) {
    feelings = [
      for (final other in feelings) other.id == feeling.id ? feeling : other,
    ];
    notifyListeners();
  }
}
