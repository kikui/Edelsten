import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/note_search.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/notes_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/note/note_form_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Mes notes : toutes, ou celles de [stone].
class NotesView extends StatelessWidget {
  const NotesView({super.key, this.stone, this.canGoBack = true});

  final Stone? stone;

  /// Faux dans un onglet du grimoire : il n'y a pas d'écran d'avant.
  final bool canGoBack;

  void _write(BuildContext context, NotesModel model, [Note? note]) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) =>
            NoteFormView(model: model, note: note, stoneId: stone?.id),
      ),
    );
  }

  void _openStone(BuildContext context, Stone stone) =>
      Navigator.pushNamed(context, RoutesNames.stone(stone.id));

  @override
  Widget build(BuildContext context) {
    final low = isLowScreen(context);
    return BaseView<NotesModel>(
      onModelReady: (model) => model.load(stone?.id),
      onReturn: (model) => model.refresh(),
      builder: (context, model, child) => Scaffold(
        // Notes illisibles : en écrire une échouerait aussi.
        // Couché, le bouton flottant cacherait les notes : voir [_writeButton].
        floatingActionButton:
            low || model.state == ViewState.busy || model.failed
            ? null
            : FloatingActionButton.extended(
                backgroundColor: Theme.of(context).colorScheme.secondary,
                foregroundColor: Theme.of(context).colorScheme.onSecondary,
                icon: const Icon(Icons.edit),
                label: const Text('Nouvelle note'),
                onPressed: () => _write(context, model),
              ),
        body: GradientBackground(
          child: SafeArea(
            // Debout, l'en-tête s'écarte lui-même du haut.
            left: low,
            top: low,
            right: low,
            bottom: low,
            child: Column(
              children: [
                if (!low) ...[
                  if (canGoBack)
                    const PageHeader()
                  else
                    const SafeArea(bottom: false, child: SizedBox(height: 16)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _title,
                  ),
                ],
                Expanded(
                  key: const ValueKey('content'),
                  child: _content(context, model, low: low),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget get _title => Heading(
    stone == null ? 'Mes notes' : 'Mes notes : ${stone!.title}',
    textAlign: TextAlign.center,
    style: Heading.page,
  );

  /// Téléphone couché ([low]), le clavier ne laisse qu'une centaine de pixels de
  /// haut : les notes trouvées passent à côté du champ, au lieu d'être dessous.
  ///
  /// Le champ garde sa place dans cet arbre, comme dans `FormPage` : déplacé,
  /// même avec une `GlobalKey`, Safari le vide quand on tourne le téléphone.
  Widget _content(BuildContext context, NotesModel model, {required bool low}) {
    final busy = model.state == ViewState.busy;
    final ready = !busy && !model.failed;
    return FormColumns(
      leading: low && canGoBack ? const BackArrow() : null,
      fields: busy && !low
          ? const Loading()
          : ListView(
              // Debout, en bas, la place du bouton « Nouvelle note ».
              padding: low
                  ? const EdgeInsets.all(8)
                  : readablePadding(
                      context,
                      const EdgeInsets.fromLTRB(20, 16, 20, 96),
                    ),
              children: [
                if (low)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _title,
                  )
                else
                  const SizedBox.shrink(),
                if (busy) const Loading(),
                if (model.failed) _retry(model),
                if (ready) ...[
                  if (model.canSearch) _searchField(model),
                  if (low)
                    _writeButton(context, model)
                  else
                    ..._notes(context, model),
                  ..._footer(context),
                ],
              ],
            ),
      side: low && ready
          ? _Results(query: model.search.text, children: _notes(context, model))
          : null,
      sideWidth: MediaQuery.sizeOf(context).width * 0.55,
    );
  }

  Widget _writeButton(BuildContext context, NotesModel model) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.secondary,
        foregroundColor: Theme.of(context).colorScheme.onSecondary,
        minimumSize: const Size.fromHeight(48),
      ),
      icon: const Icon(Icons.edit),
      label: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('Nouvelle note'),
      ),
      onPressed: () => _write(context, model),
    ),
  );

  Widget _retry(NotesModel model) =>
      RetryMessage('Notes illisibles.', onRetry: () => model.load(stone?.id));

  /// Les notes à montrer, et combien une recherche en trouve.
  List<Widget> _notes(BuildContext context, NotesModel model) {
    final found = model.found;
    return [
      if (model.searching) _count(found),
      if (model.notes.isEmpty && !model.searching)
        MessageText(
          stone == null
              ? 'Aucune note pour l’instant.'
              : 'Aucune note sur cette pierre.',
        ),
      for (final item in found.notes) _card(context, model, item),
    ];
  }

  List<Widget> _footer(BuildContext context) => [
    const Text(
      'Tes notes restent sur cet appareil : personne d’autre ne les voit, '
      'sauf celles que tu partages. Effacer les données de l’appli les '
      'efface aussi.',
      textAlign: TextAlign.center,
      style: TextStyle(color: Palette.soft, fontSize: 12),
    ),
    if (stone == null)
      TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: Colors.white),
        icon: const Icon(Icons.save_alt),
        label: const Text('Les sauver ou les reprendre'),
        onPressed: () => Navigator.pushNamed(context, RoutesNames.backup),
      ),
  ];

  Widget _searchField(NotesModel model) {
    final typed = model.search.text.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        // Le bouton compte comme le champ : le toucher ne ferme pas le clavier.
        child: TextFieldTapRegion(
          child: Row(
            children: [
              // La croix ne rend pas le champ : dans un navigateur, la page le
              // quitte pour le bouton touché, et le reprendre dans le même geste
              // échoue (il semble choisi, mais la frappe se perd).
              IconButton(
                tooltip: typed ? 'Effacer la recherche' : 'Rechercher',
                icon: Icon(typed ? Icons.close : Icons.search),
                onPressed: typed
                    ? model.search.clear
                    : model.searchFocus.requestFocus,
              ),
              Expanded(
                child: TextField(
                  controller: model.search,
                  focusNode: model.searchFocus,
                  autocorrect: false,
                  textInputAction: TextInputAction.search,
                  // Voir `StoneSearchBar` : l'infobulle ferait perdre la frappe.
                  onChanged: (_) => Tooltip.dismissAllToolTips(),
                  onTapOutside: (_) => model.searchFocus.unfocus(),
                  decoration: InputDecoration(
                    label: FittingLabel(
                      stone == null
                          ? 'Un mot, ou une pierre'
                          : 'Un mot de ces notes',
                    ),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }

  /// Un lecteur d'écran l'annonce pendant la frappe.
  Widget _count(NoteSearch found) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      container: true,
      liveRegion: true,
      child: Text(
        switch (found.notes.length) {
          0 => 'Aucune note trouvée.',
          _ when found.approximate => 'Aucune note à ce nom. Nom proche :',
          1 => '1 note trouvée',
          final count => '$count notes trouvées',
        },
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white),
      ),
    ),
  );

  Widget _card(BuildContext context, NotesModel model, FoundNote found) {
    final note = found.note;
    final linked = stone ?? model.stoneOf(note.stoneId);
    return NoteCard(
      key: ValueKey(note.id),
      note: note,
      excerpt: noteExcerpt(note.text, model.search.text),
      stoneTitle: linked?.title,
      otherName: found.otherName,
      onTap: () => _write(context, model, note),
      // Sur les notes d'une pierre, la rappeler sur chacune n'apprend rien.
      onOpenStone: linked == null || stone != null
          ? null
          : () => _openStone(context, linked),
      onDelete: () => model.delete(note),
    );
  }
}

/// Les notes à côté du champ. Une autre recherche les reprend du début : elles
/// ont leur propre défilement, que taper dans le champ ne touche pas.
class _Results extends StatefulWidget {
  const _Results({required this.query, required this.children});

  final String query;
  final List<Widget> children;

  @override
  State<_Results> createState() => _ResultsState();
}

class _ResultsState extends State<_Results> {
  final ScrollController _scroll = ScrollController();

  @override
  void didUpdateWidget(_Results old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query && _scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    controller: _scroll,
    padding: const EdgeInsets.all(8),
    children: widget.children,
  );
}
