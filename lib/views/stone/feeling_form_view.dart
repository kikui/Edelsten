import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/text_filter.dart';
import 'package:edelsten/core/viewmodels/feelings_model.dart';
import 'package:edelsten/views/widgets/common/draft_keeper.dart';
import 'package:edelsten/views/widgets/common/failure_text.dart';
import 'package:edelsten/views/widgets/common/fitting_label.dart';
import 'package:edelsten/views/widgets/common/heading.dart';
import 'package:edelsten/views/widgets/common/unsaved_guard.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Écrire son ressenti : des mots de la liste commune, des chakras et un texte
/// libre si on veut, un pseudo. Se ferme une fois publié ; en cas d'échec, rien de tapé n'est perdu.
class FeelingFormView extends StatefulWidget {
  const FeelingFormView({
    super.key,
    required this.stoneTitle,
    required this.model,
  });

  final String stoneTitle;
  final FeelingsModel model;

  @override
  State<FeelingFormView> createState() => _FeelingFormViewState();
}

class _FeelingFormViewState extends State<FeelingFormView> with DraftKeeper {
  final Set<FeelingWord> _words = {};
  final Set<Chakra> _chakras = {};
  final TextEditingController _text = TextEditingController();
  late final TextEditingController _author = TextEditingController(
    text: widget.model.pseudo,
  );
  bool _publishing = false;
  bool _failed = false;

  @override
  String get draftId => 'feeling/${widget.model.stoneId}';

  @override
  Map<String, dynamic> get draft => {
    'words': [
      for (final word in FeelingWord.values)
        if (_words.contains(word)) word.name,
    ],
    'chakras': [
      for (final chakra in Chakra.values)
        if (_chakras.contains(chakra)) chakra.name,
    ],
    'text': _text.text,
    'author': _author.text,
  };

  @override
  void fill(Map<String, dynamic> draft) {
    final {
      'words': List words,
      'chakras': List chakras,
      'text': String text,
      'author': String author,
    } = draft;
    _words
      ..clear()
      ..addAll(FeelingWord.values.where((word) => words.contains(word.name)));
    _chakras
      ..clear()
      ..addAll(Chakra.values.where((chakra) => chakras.contains(chakra.name)));
    _text.text = text;
    _author.text = author;
  }

  @override
  void dispose() {
    _text.dispose();
    _author.dispose();
    super.dispose();
  }

  /// Ce qu'il reste à faire avant de publier, ou null.
  String? get _missing {
    if (_words.isEmpty) return 'Choisis au moins un mot.';
    if (_author.text.trim().isEmpty) return 'Choisis un pseudo.';
    return null;
  }

  Future<void> _publish() async {
    // Sur un téléphone, le clavier cacherait la suite.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _publishing = true;
      _failed = false;
    });
    final published = await widget.model.publish(
      author: _author.text,
      words: {..._words},
      chakras: {..._chakras},
      text: _text.text,
    );
    if (!mounted) return;
    if (published) {
      await dropDraft();
      if (mounted) Navigator.pop(context);
    } else {
      if (!widget.model.isSample) await keepDraft();
      if (!mounted) return;
      setState(() {
        _publishing = false;
        _failed = true;
      });
    }
  }

  Widget _chips<T>(List<T> all, Set<T> chosen, String Function(T) label) =>
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final one in all)
            FilterChip(
              label: Text(label(one)),
              selected: chosen.contains(one),
              onSelected: (selected) => setState(
                () => selected ? chosen.add(one) : chosen.remove(one),
              ),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final textProblem = TextProblem.of(_text.text);
    final authorProblem = TextProblem.of(_author.text);
    final refused = textProblem != null || authorProblem != null;
    final missing = refused
        ? 'Corrige ce qui est en rouge pour publier.'
        : _missing;
    final hint = _failed
        ? failureText('Publication impossible', isSample: widget.model.isSample)
        : missing;
    return UnsavedGuard(
      // Pendant l'envoi, partir n'annule rien.
      unsaved:
          !_publishing &&
          !isKept &&
          (_words.isNotEmpty ||
              _chakras.isNotEmpty ||
              _text.text.trim().isNotEmpty),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Fermer',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.maybePop(context),
          ),
          title: Text(widget.stoneTitle),
        ),
        body: SafeArea(
          child: ListView(
            padding: readablePadding(context, const EdgeInsets.all(20)),
            children: [
              draftNotice,
              const Heading(
                'Que ressens-tu avec cette pierre ?',
                style: Heading.light,
              ),
              const SizedBox(height: 8),
              _chips(FeelingWord.values, _words, (word) => word.label),
              const SizedBox(height: 20),
              const Heading(
                'Sur quels chakras agit-elle pour toi ? (facultatif)',
                style: Heading.light,
              ),
              const SizedBox(height: 8),
              _chips(Chakra.values, _chakras, (chakra) => chakra.label),
              const SizedBox(height: 20),
              TextField(
                controller: _text,
                minLines: 3,
                maxLines: 8,
                maxLength: Feeling.maxTextLength,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  label: FittingLabel('Avec tes mots (facultatif)'),
                  alignLabelWithHint: true,
                  errorMaxLines: 6,
                  errorText: textProblem?.message,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _author,
                maxLength: Feeling.maxAuthorLength,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  label: FittingLabel('Pseudo'),
                  errorMaxLines: 6,
                  errorText: authorProblem?.message,
                  helperText: 'Montré avec ton ressenti. Évite ton vrai nom.',
                  helperMaxLines: 4,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              if (hint != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Semantics(
                    container: true,
                    liveRegion: true,
                    child: Text(
                      hint,
                      textAlign: TextAlign.center,
                      style: _failed
                          ? TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            )
                          : null,
                    ),
                  ),
                ),
              FilledButton(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
                onPressed: missing != null || _publishing ? null : _publish,
                child: Text(_publishing ? 'Publication…' : 'Publier'),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  widget.model.isSample
                      ? 'Pour l’instant, ton ressenti reste sur cet appareil.'
                      : 'Visible par tout le monde. Tu pourras le supprimer, '
                            'seulement depuis cet appareil.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
