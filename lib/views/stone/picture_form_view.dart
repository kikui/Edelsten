import 'package:edelsten/core/commons_file.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/services/commons_lookup.dart';
import 'package:edelsten/core/text_filter.dart';
import 'package:edelsten/core/viewmodels/corrections_model.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Proposer une photo de Wikimedia Commons : son lien, puis un pseudo. L'auteur
/// et la licence viennent de Commons, jamais de la personne. Se ferme une fois
/// publiée ; en cas d'échec, rien de tapé n'est perdu.
class PictureFormView extends StatefulWidget {
  const PictureFormView({super.key, required this.stone, required this.model});

  final Stone stone;
  final CorrectionsModel model;

  @override
  State<PictureFormView> createState() => _PictureFormViewState();
}

class _PictureFormViewState extends State<PictureFormView> with DraftKeeper {
  final TextEditingController _link = TextEditingController();
  late final TextEditingController _author = TextEditingController(
    text: widget.model.pseudo,
  );

  CommonsPicture? _found;

  /// Pourquoi la photo cherchée ne peut pas être proposée.
  String? _problem;
  bool _busy = false;
  bool _publishing = false;
  bool _failed = false;

  @override
  String get draftId => 'picture/${widget.stone.id}';

  /// La photo trouvée n'y est pas : Commons redira son auteur et sa licence.
  @override
  Map<String, dynamic> get draft => {
    'link': _link.text,
    'author': _author.text,
  };

  @override
  void fill(Map<String, dynamic> draft) {
    final {'link': String link, 'author': String author} = draft;
    _link.text = link;
    _author.text = author;
    _found = null;
    _problem = null;
  }

  @override
  void dispose() {
    _link.dispose();
    _author.dispose();
    super.dispose();
  }

  void _changeLink() => setState(() {
    _found = null;
    _problem = null;
  });

  Future<void> _search() async {
    final link = _link.text;
    // Sur un téléphone, le clavier cacherait la photo trouvée.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _problem = null;
    });
    CommonsPicture? found;
    String? problem;
    try {
      found = await widget.model.findPicture(CommonsFile.parse(link)!);
    } on PictureProblem catch (refusal) {
      problem = refusal.message;
    } catch (_) {
      // Commons est en ligne, même avec la communauté d'exemple.
      problem = failureText(
        'Wikimedia Commons ne répond pas',
        isSample: false,
        community: false,
      );
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      // Le lien a changé entre-temps : cette réponse n'est plus la sienne.
      if (_link.text != link) return;
      _found = found;
      _problem = problem;
    });
  }

  Future<void> _publish() async {
    // Sur un téléphone, le clavier cacherait la suite.
    FocusManager.instance.primaryFocus?.unfocus();
    final (:file, :author, :license) = _found!;
    setState(() {
      _busy = _publishing = true;
      _failed = false;
    });
    final published = await widget.model.propose(
      field: StoneField.picture,
      value: author,
      source: file.url,
      license: license,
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
        _busy = _publishing = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;
    final typed = _link.text.trim().isNotEmpty;
    final file = CommonsFile.parse(_link.text);
    final authorProblem = TextProblem.of(_author.text);
    final missing = authorProblem != null
        ? 'Corrige ce qui est en rouge pour publier.'
        : _author.text.trim().isEmpty
        ? 'Choisis un pseudo.'
        : null;
    final hint = _failed
        ? failureText('Publication impossible', isSample: widget.model.isSample)
        : missing;
    return UnsavedGuard(
      // Pendant l'envoi, partir n'annule rien.
      unsaved: !_publishing && !isKept && typed,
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
              const Heading(
                'Ajouter une photo de Wikimedia Commons',
                style: Heading.light,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _link,
                keyboardType: TextInputType.url,
                autocorrect: false,
                // Pendant la publication, la photo choisie ne change plus.
                readOnly: _busy && found != null,
                onChanged: (_) => _changeLink(),
                decoration: InputDecoration(
                  label: FittingLabel('Le lien de la photo'),
                  hintText: 'https://commons.wikimedia.org/wiki/File:…',
                  hintMaxLines: 3,
                  errorMaxLines: 6,
                  errorText: typed && file == null
                      ? 'Pas le lien d’une photo JPEG ou PNG de Commons.'
                      : _problem,
                  helperText:
                      'Une photo où l’on voit bien cette pierre. Licences '
                      'acceptées : CC0, domaine public, CC BY et CC BY-SA.',
                  helperMaxLines: 4,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              if (found == null)
                FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                  ),
                  onPressed: file == null || _busy ? null : _search,
                  child: Text(_busy ? 'Recherche…' : 'Chercher la photo'),
                )
              else ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: CreditedPicture(
                      StonePicture.commons(
                        found.file,
                        author: found.author,
                        license: found.license,
                      ),
                      stoneTitle: widget.stone.title,
                    ),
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
                    helperText: 'Montré avec la photo. Évite ton vrai nom.',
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
                  onPressed: missing != null || _busy ? null : _publish,
                  child: Text(_publishing ? 'Publication…' : 'Publier'),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    widget.model.isSample
                        ? 'Pour l’instant, ta photo reste sur cet appareil.'
                        : 'Visible par tout le monde. Tu pourras la supprimer, '
                              'seulement depuis cet appareil.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
