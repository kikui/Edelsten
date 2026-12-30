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
    final stone = this.stone;
    return BaseView<NotesModel>(
      onModelReady: (model) => model.load(stone?.id),
      onReturn: (model) => model.refresh(),
      builder: (context, model, child) => Scaffold(
        // Notes illisibles : en écrire une échouerait aussi.
        floatingActionButton: model.state == ViewState.busy || model.failed
            ? null
            : FloatingActionButton.extended(
                backgroundColor: Theme.of(context).colorScheme.secondary,
                foregroundColor: Theme.of(context).colorScheme.onSecondary,
                icon: const Icon(Icons.edit),
                label: const Text('Nouvelle note'),
                onPressed: () => _write(context, model),
              ),
        body: GradientBackground(
          child: Column(
            children: [
              if (canGoBack)
                const PageHeader()
              else
                const SafeArea(bottom: false, child: SizedBox(height: 16)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Heading(
                  stone == null ? 'Mes notes' : 'Mes notes : ${stone.title}',
                  textAlign: TextAlign.center,
                  style: Heading.page,
                ),
              ),
              Expanded(child: _content(context, model)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, NotesModel model) {
    if (model.state == ViewState.busy) {
      return const Loading();
    }
    final shown = model.failed ? const <Note>[] : model.visibleNotes;
    return ListView(
      // En bas, la place du bouton « Nouvelle note ».
      padding: readablePadding(
        context,
        const EdgeInsets.fromLTRB(20, 16, 20, 96),
      ),
      children: [
        if (model.failed)
          RetryMessage(
            'Notes illisibles.',
            onRetry: () => model.load(stone?.id),
          )
        else ...[
          if (model.canSearch) _searchField(model),
          if (model.searching) _count(shown.length),
          if (model.notes.isEmpty && !model.searching)
            MessageText(
              stone == null
                  ? 'Aucune note pour l’instant.'
                  : 'Aucune note sur cette pierre.',
            ),
          for (final note in shown) _card(context, model, note),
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
        ],
      ],
    );
  }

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
  Widget _count(int found) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      container: true,
      liveRegion: true,
      child: Text(
        switch (found) {
          0 => 'Aucune note trouvée.',
          1 => '1 note trouvée',
          _ => '$found notes trouvées',
        },
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white),
      ),
    ),
  );

  Widget _card(BuildContext context, NotesModel model, Note note) {
    final linked = stone ?? model.stoneOf(note.stoneId);
    return NoteCard(
      key: ValueKey(note.id),
      note: note,
      excerpt: noteExcerpt(note.text, model.search.text),
      stoneTitle: linked?.title,
      onTap: () => _write(context, model, note),
      // Sur les notes d'une pierre, la rappeler sur chacune n'apprend rien.
      onOpenStone: linked == null || stone != null
          ? null
          : () => _openStone(context, linked),
      onDelete: () => model.delete(note),
    );
  }
}
