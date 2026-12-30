import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/source_url.dart';
import 'package:edelsten/core/text_filter.dart';
import 'package:edelsten/core/viewmodels/corrections_model.dart';
import 'package:edelsten/views/widgets/common/draft_keeper.dart';
import 'package:edelsten/views/widgets/common/failure_text.dart';
import 'package:edelsten/views/widgets/common/fitting_label.dart';
import 'package:edelsten/views/widgets/common/heading.dart';
import 'package:edelsten/views/widgets/common/unsaved_guard.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Proposer une correction : la donnée, ce qu'il faudrait lire, la page qui le
/// dit, un pseudo. Se ferme une fois publiée ; en cas d'échec, rien de tapé
/// n'est perdu.
class CorrectionFormView extends StatefulWidget {
  const CorrectionFormView({
    super.key,
    required this.stone,
    required this.model,
  });

  final Stone stone;
  final CorrectionsModel model;

  @override
  State<CorrectionFormView> createState() => _CorrectionFormViewState();
}

class _CorrectionFormViewState extends State<CorrectionFormView>
    with DraftKeeper {
  StoneField? _field;
  final TextEditingController _value = TextEditingController();
  final TextEditingController _source = TextEditingController();
  late final TextEditingController _author = TextEditingController(
    text: widget.model.pseudo,
  );
  bool _publishing = false;
  bool _failed = false;

  @override
  String get draftId => 'correction/${widget.stone.id}';

  @override
  Map<String, dynamic> get draft => {
    'field': _field?.name,
    'value': _value.text,
    'source': _source.text,
    'author': _author.text,
  };

  @override
  void fill(Map<String, dynamic> draft) {
    final {
      'field': String? name,
      'value': String value,
      'source': String source,
      'author': String author,
    } = draft;
    final field = StoneField.values.asNameMap()[name];
    // Corrigée depuis, d'un autre onglet : elle ne se choisit plus.
    _field = field == null || widget.model.hasMine(field) ? null : field;
    _value.text = value;
    _source.text = source;
    _author.text = author;
  }

  @override
  void dispose() {
    _value.dispose();
    _source.dispose();
    _author.dispose();
    super.dispose();
  }

  /// Ce que la fiche dit de la donnée choisie.
  String get _current => _field?.of(widget.stone) ?? '';

  /// Part du texte de la fiche : le plus souvent, un détail est à changer. Un
  /// texte déjà modifié reste.
  void _choose(StoneField field) {
    final untouched = _value.text.trim() == _current;
    setState(() {
      _field = field;
      if (untouched) _value.text = _current;
    });
  }

  /// Ce qu'il reste à faire avant de publier, ou null.
  String? get _missing {
    if (_field == null) return 'Choisis la donnée à corriger.';
    if (_value.text.trim().isEmpty) return 'Écris ce qu’il faudrait lire.';
    if (_value.text.trim() == _current) {
      return 'C’est ce que dit déjà la fiche.';
    }
    if (_source.text.trim().isEmpty) return 'Donne la page qui le dit.';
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
    final published = await widget.model.propose(
      field: _field!,
      value: _value.text,
      source: SourceUrl.parse(_source.text)!,
      author: _author.text,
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

  @override
  Widget build(BuildContext context) {
    final valueProblem = TextProblem.of(_value.text);
    final authorProblem = TextProblem.of(_author.text);
    final sourceRefused =
        _source.text.trim().isNotEmpty && SourceUrl.parse(_source.text) == null;
    final refused =
        valueProblem != null || authorProblem != null || sourceRefused;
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
          (_value.text.trim() != _current || _source.text.trim().isNotEmpty),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Fermer',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.maybePop(context),
          ),
          title: Text(widget.stone.title),
        ),
        body: SafeArea(
          child: ListView(
            padding: readablePadding(context, const EdgeInsets.all(20)),
            children: [
              draftNotice,
              const Heading('Quelle donnée corriger ?', style: Heading.light),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final field in StoneField.facts)
                    ChoiceChip(
                      label: FittingLabel(field.label),
                      selected: _field == field,
                      onSelected: widget.model.hasMine(field)
                          ? null
                          : (_) => _choose(field),
                    ),
                ],
              ),
              if (StoneField.facts.any(widget.model.hasMine))
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'En gris : tu l’as déjà corrigée. Supprime ta correction pour '
                    'en proposer une autre.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              const SizedBox(height: 20),
              TextField(
                controller: _value,
                minLines: 2,
                maxLines: 8,
                maxLength: Correction.maxValueLength,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  label: FittingLabel('Ce qu’il faudrait lire'),
                  alignLabelWithHint: true,
                  errorMaxLines: 6,
                  errorText: valueProblem?.message,
                  helperText: 'Avec tes mots, sans recopier la page.',
                  helperMaxLines: 4,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _source,
                keyboardType: TextInputType.url,
                autocorrect: false,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  label: FittingLabel('Source : l’adresse de la page'),
                  hintText: 'https://fr.wikipedia.org/wiki/…',
                  hintMaxLines: 3,
                  errorMaxLines: 6,
                  errorText: sourceRefused
                      ? 'Pas la page d’un site accepté.'
                      : null,
                  helperText: 'Sites acceptés : ${SourceUrl.sites.join(', ')}.',
                  helperMaxLines: 8,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _author,
                maxLength: Feeling.maxAuthorLength,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  label: FittingLabel('Pseudo'),
                  errorMaxLines: 6,
                  errorText: authorProblem?.message,
                  helperText: 'Montré avec ta correction. Évite ton vrai nom.',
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
                      ? 'Pour l’instant, ta correction reste sur cet appareil.'
                      : 'Visible par tout le monde. Tu pourras la supprimer, '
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
