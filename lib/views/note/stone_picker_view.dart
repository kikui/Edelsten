import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/name_search.dart';
import 'package:edelsten/views/widgets/common/fitting_label.dart';
import 'package:edelsten/views/widgets/common/form_page.dart';
import 'package:edelsten/views/widgets/common/heading.dart';
import 'package:edelsten/views/widgets/common/wide_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Choisir une pierre par son nom ; se ferme en rendant la pierre touchée.
class StonePickerView extends StatefulWidget {
  const StonePickerView({
    super.key,
    required this.stones,
    this.title = 'Choisir une pierre',
  });

  final List<Stone> stones;
  final String title;

  @override
  State<StonePickerView> createState() => _StonePickerViewState();
}

class _StonePickerViewState extends State<StonePickerView> {
  /// Garde le champ, son texte et le clavier quand on tourne le téléphone.
  final GlobalKey _field = GlobalKey();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final close = IconButton(
      tooltip: 'Fermer',
      icon: const Icon(Icons.close),
      onPressed: () => Navigator.pop(context),
    );
    final field = TextField(
      key: _field,
      onChanged: (query) => setState(() => _query = query),
      decoration: const InputDecoration(
        label: FittingLabel('Nom de la pierre'),
        prefixIcon: Icon(Icons.search),
        border: OutlineInputBorder(),
      ),
    );
    // Téléphone couché, le clavier ne laisse pas la place de mettre les pierres
    // sous le champ : elles passent à côté.
    if (isLowScreen(context)) {
      return Scaffold(
        body: SafeArea(
          child: FormColumns(
            leading: close,
            fields: ListView(
              padding: const EdgeInsets.all(8),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Heading(widget.title, style: Heading.light),
                ),
                field,
              ],
            ),
            side: _results(context),
            sideWidth: MediaQuery.sizeOf(context).width * 0.45,
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(leading: close, title: Text(widget.title)),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: readablePadding(
                context,
                const EdgeInsets.fromLTRB(20, 12, 20, 8),
              ),
              child: field,
            ),
            Expanded(child: _results(context)),
          ],
        ),
      ),
    );
  }

  Widget _results(BuildContext context) {
    final found = searchByName(widget.stones, _query);
    if (found.isEmpty) {
      return Padding(
        padding: readablePadding(context, const EdgeInsets.all(20)),
        child: const Text('Aucune pierre à ce nom.'),
      );
    }
    return ListView(
      // Null : les marges de l'appareil, comme sans marge donnée.
      padding: isWideScreen(context)
          ? readablePadding(context, EdgeInsets.zero)
          : null,
      children: [
        for (final stone in found)
          ListTile(
            title: Text(stone.title),
            onTap: () => Navigator.pop(context, stone),
          ),
      ],
    );
  }
}
