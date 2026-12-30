import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/viewmodels/notes_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/common/page_header.dart';
import 'package:material_ui/material_ui.dart';

/// Sur une fiche : mes notes liées à cette pierre, avec leur nombre.
class StoneNotesButton extends StatelessWidget {
  const StoneNotesButton({super.key, required this.stone});

  final Stone stone;

  @override
  Widget build(BuildContext context) {
    return BaseView<NotesModel>(
      onModelReady: (model) => model.load(stone.id),
      onReturn: (model) => model.refresh(),
      builder: (context, model, child) => IconButton(
        tooltip: 'Mes notes sur cette pierre',
        style: PageHeader.button,
        icon: Badge(
          isLabelVisible: model.notes.isNotEmpty,
          backgroundColor: Theme.of(context).colorScheme.secondary,
          textColor: Theme.of(context).colorScheme.onSecondary,
          label: Text('${model.notes.length}'),
          child: const Icon(Icons.book, color: Colors.white, size: 30),
        ),
        onPressed: () =>
            Navigator.pushNamed(context, RoutesNames.notes, arguments: stone),
      ),
    );
  }
}
