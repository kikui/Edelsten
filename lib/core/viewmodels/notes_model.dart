import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/note_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';

/// Mes notes : toutes, ou celles d'une pierre. Les actions rendent faux en cas
/// d'échec, sans rien changer à l'écran.
class NotesModel extends BaseModel {
  final NoteRepository _noteRepo = locator<NoteRepository>();
  final StoneRepository _stoneRepo = locator<StoneRepository>();

  String? _stoneId;
  List<Note> notes = const [];

  /// Les pierres qu'on peut lier ; vide si le catalogue est illisible, ce qui
  /// n'empêche pas de lire ses notes.
  List<Stone> stones = const [];
  bool failed = false;

  Stone? stoneOf(String? stoneId) {
    for (final stone in stones) {
      if (stone.id == stoneId) return stone;
    }
    return null;
  }

  /// Toutes les notes, ou seulement celles liées à [stoneId].
  Future<void> load([String? stoneId]) async {
    _stoneId = stoneId;
    failed = false;
    setState(ViewState.busy);
    try {
      stones = await _stoneRepo.getAllStones();
    } catch (_) {
      // Voir [stones].
    }
    try {
      await _read();
    } catch (_) {
      failed = true;
    }
    setState(ViewState.idle);
  }

  /// Au retour d'un autre écran. En cas d'échec, ce qui est affiché reste.
  Future<void> refresh() async {
    try {
      await _read();
      failed = false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _read() async {
    final all = await _noteRepo.getNotes();
    final stoneId = _stoneId;
    notes = stoneId == null
        ? all
        : [
            for (final note in all)
              if (note.stoneId == stoneId) note,
          ];
  }

  /// Remplace [note], ou en crée une si elle est nulle.
  Future<bool> save({Note? note, required String text, String? stoneId}) =>
      _write(
        () => _noteRepo.save(id: note?.id, text: text.trim(), stoneId: stoneId),
      );

  Future<bool> delete(Note note) => _write(() => _noteRepo.delete(note.id));

  Future<bool> _write(Future<void> Function() write) async {
    try {
      await write();
    } catch (_) {
      return false;
    }
    await refresh();
    return true;
  }
}
