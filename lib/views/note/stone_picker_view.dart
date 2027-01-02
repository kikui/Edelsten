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
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final low = isLowScreen(context);
    final close = IconButton(
      tooltip: 'Fermer',
      icon: const Icon(Icons.close),
      onPressed: () => Navigator.pop(context),
    );
    // Téléphone couché, le clavier ne laisse pas la place de mettre les pierres
    // sous le champ : elles passent à côté.
    //
    // Le champ garde sa place dans cet arbre, comme dans `FormPage` : déplacé,
    // même avec une `GlobalKey`, Safari le vide quand on tourne le téléphone.
    return Scaffold(
      appBar: low ? null : AppBar(leading: close, title: Text(widget.title)),
      body: SafeArea(
        child: FormColumns(
          leading: low ? close : null,
          fields: Column(
            children: [
              Flexible(
                // Debout, juste la hauteur du champ ; couché, toute la hauteur.
                flex: low ? 1 : 0,
                child: ListView(
                  shrinkWrap: true,
                  primary: false,
                  padding: low
                      ? const EdgeInsets.all(8)
                      : readablePadding(
                          context,
                          const EdgeInsets.fromLTRB(20, 12, 20, 8),
                        ),
                  children: [
                    if (low)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Heading(widget.title, style: Heading.light),
                      )
                    else
                      const SizedBox.shrink(),
                    TextField(
                      onChanged: (query) => setState(() => _query = query),
                      decoration: const InputDecoration(
                        label: FittingLabel('Nom de la pierre'),
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              if (!low) Expanded(child: _results(context)),
            ],
          ),
          side: low ? _results(context) : null,
          sideWidth: MediaQuery.sizeOf(context).width * 0.45,
        ),
      ),
    );
  }

  Widget _results(BuildContext context) {
    final found = searchByName(widget.stones, _query).stones;
    if (found.isEmpty) {
      return Padding(
        padding: readablePadding(context, const EdgeInsets.all(20)),
        child: const Text('Aucune pierre à ce nom.'),
      );
    }
    return ListView(
      // Reprises du début à chaque lettre. Une liste défilée puis raccourcie
      // garde aussi, sur le web, un décalage pour les lecteurs d'écran.
      key: ValueKey(_query),
      // Null : les marges de l'appareil, comme sans marge donnée.
      padding: isWideScreen(context)
          ? readablePadding(context, EdgeInsets.zero)
          : null,
      children: [
        for (final stone in found)
          ListTile(
            title: Text(stone.title),
            subtitle: switch (otherNameFound(stone, _query)) {
              final other? => Text(other),
              null => null,
            },
            onTap: () => Navigator.pop(context, stone),
          ),
      ],
    );
  }
}
