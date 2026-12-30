import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/viewmodels/notes_model.dart';
import 'package:edelsten/views/note/stone_picker_view.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:material_ui/material_ui.dart';

/// Écrire une note ou la modifier. Se ferme une fois enregistrée ; un texte
/// tapé ne se perd jamais sans avoir demandé.
class NoteFormView extends StatefulWidget {
  const NoteFormView({super.key, required this.model, this.note, this.stoneId});

  final NotesModel model;

  /// Null pour une nouvelle note.
  final Note? note;

  /// La pierre liée d'avance à une nouvelle note.
  final String? stoneId;

  @override
  State<NoteFormView> createState() => _NoteFormViewState();
}

class _NoteFormViewState extends State<NoteFormView> {
  late final String _firstText = widget.note?.text ?? '';
  late final String? _firstStoneId = widget.note == null
      ? widget.stoneId
      : widget.note!.stoneId;

  late final TextEditingController _text = TextEditingController(
    text: _firstText,
  );
  late String? _stoneId = _firstStoneId;
  bool _saving = false;
  bool _failed = false;

  bool get _changed => _text.text != _firstText || _stoneId != _firstStoneId;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    final saved = await widget.model.save(
      note: widget.note,
      text: _text.text,
      stoneId: _stoneId,
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  Future<void> _close() async {
    // L'enregistrement en cours fermera la page lui-même.
    if (_saving) return;
    final abandoned = await confirmLoss(
      context,
      title: 'Quitter sans enregistrer\u00a0?',
      content: 'Ce que tu viens de changer sera perdu.',
      action: 'Quitter',
      keep: 'Rester',
    );
    if (abandoned && mounted) Navigator.pop(context);
  }

  Future<void> _pickStone() async {
    final stone = await Navigator.push(
      context,
      MaterialPageRoute<Stone>(
        fullscreenDialog: true,
        builder: (_) => StonePickerView(stones: widget.model.stones),
      ),
    );
    if (stone != null && mounted) setState(() => _stoneId = stone.id);
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _changed && _text.text.trim().isNotEmpty && !_saving;
    return PopScope(
      canPop: !_changed && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Fermer',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.maybePop(context),
          ),
          title: Text(widget.note == null ? 'Nouvelle note' : 'Ma note'),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextField(
                controller: _text,
                readOnly: _saving,
                autofocus: widget.note == null,
                minLines: 6,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  label: FittingLabel('Ta note'),
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Align(alignment: Alignment.centerLeft, child: _stoneLink()),
              const SizedBox(height: 12),
              if (_failed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      'Enregistrement impossible, réessaye.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              FilledButton(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
                onPressed: canSave ? _save : null,
                child: const Text('Enregistrer'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stoneLink() {
    final pick = _saving || widget.model.stones.isEmpty ? null : _pickStone;
    final stoneId = _stoneId;
    if (stoneId == null) {
      return OutlinedButton.icon(
        icon: const Icon(Icons.link),
        label: const Text('Lier à une pierre'),
        onPressed: pick,
      );
    }
    return InputChip(
      avatar: const Icon(Icons.link),
      label: Text(widget.model.stoneOf(stoneId)?.title ?? stoneId),
      tooltip: 'Changer de pierre',
      onPressed: pick,
      deleteButtonTooltipMessage: 'Ne plus lier',
      onDeleted: _saving ? null : () => setState(() => _stoneId = null),
    );
  }
}
