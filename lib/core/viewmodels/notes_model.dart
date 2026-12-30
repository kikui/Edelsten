import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/note_search.dart';
import 'package:edelsten/core/repositories/note_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter/widgets.dart';

/// Mes notes : toutes, ou celles d'une pierre. Les actions rendent faux en cas
/// d'échec, sans rien changer à l'écran.
class NotesModel extends BaseModel {
  NotesModel() {
    search.addListener(notifyListeners);
  }

  final NoteRepository _noteRepo = locator<NoteRepository>();
  final StoneRepository _stoneRepo = locator<StoneRepository>();

  /// Ce qu'on cherche dans [notes]. Rien n'est relu, et rien n'est gardé.
  final TextEditingController search = TextEditingController();
  final FocusNode searchFocus = FocusNode();

  String? _stoneId;
  List<Note> notes = const [];

  bool get searching => search.text.trim().isNotEmpty;

  /// Une seule note : rien à chercher.
  bool get canSearch => notes.length > 1 || search.text.isNotEmpty;

  /// Les notes à montrer : celles qu'on cherche, ou toutes.
  List<Note> get visibleNotes => [
    for (final note in notes)
      if (_isFound(note)) note,
  ];

  /// Sur les notes d'une pierre, son nom les trouverait toutes : il ne compte
  /// que s'il est écrit dans le texte.
  bool _isFound(Note note) => noteMatches(
    note,
    search.text,
    stoneTitle: _stoneId == null ? stoneOf(note.stoneId)?.title : null,
  );

  void clearSearch() {
    search.clear();
    // Le bouton touché disparaît : on reste dans le champ.
    searchFocus.requestFocus();
  }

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

  /// Remplace [note], ou en crée une si elle est nulle. Une recherche qui ne la
  /// trouverait pas s'efface : on la croirait perdue.
  Future<bool> save({Note? note, required String text, String? stoneId}) async {
    final known = {for (final note in notes) note.id};
    final saved = await _write(
      () => _noteRepo.save(id: note?.id, text: text.trim(), stoneId: stoneId),
    );
    if (saved &&
        notes.any(
          (other) =>
              (other.id == note?.id || !known.contains(other.id)) &&
              !_isFound(other),
        )) {
      search.clear();
    }
    return saved;
  }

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

  @override
  void dispose() {
    search.dispose();
    searchFocus.dispose();
    super.dispose();
  }
}
