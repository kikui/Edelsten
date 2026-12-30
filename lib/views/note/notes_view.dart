import 'package:edelsten/core/models/model.dart';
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
          if (model.notes.isEmpty)
            MessageText(
              stone == null
                  ? 'Aucune note pour l’instant.'
                  : 'Aucune note sur cette pierre.',
            ),
          for (final note in model.notes) _card(context, model, note),
          const Text(
            'Tes notes restent sur cet appareil : personne d’autre ne les voit, '
            'et effacer les données de l’appli les efface aussi.',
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

  Widget _card(BuildContext context, NotesModel model, Note note) {
    // Sur les notes d'une pierre, la rappeler sur chacune n'apprend rien.
    final linked = stone == null ? model.stoneOf(note.stoneId) : null;
    return NoteCard(
      key: ValueKey(note.id),
      note: note,
      stoneTitle: linked?.title,
      onTap: () => _write(context, model, note),
      onOpenStone: linked == null ? null : () => _openStone(context, linked),
      onDelete: () => model.delete(note),
    );
  }
}
