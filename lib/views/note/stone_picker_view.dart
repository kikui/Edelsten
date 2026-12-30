import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/name_search.dart';
import 'package:edelsten/views/widgets/common/fitting_label.dart';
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
    final found = searchByName(widget.stones, _query);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Fermer',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(widget.title),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: readablePadding(
                context,
                const EdgeInsets.fromLTRB(20, 12, 20, 8),
              ),
              child: TextField(
                onChanged: (query) => setState(() => _query = query),
                decoration: const InputDecoration(
                  label: FittingLabel('Nom de la pierre'),
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Expanded(
              child: found.isEmpty
                  ? Padding(
                      padding: readablePadding(
                        context,
                        const EdgeInsets.all(20),
                      ),
                      child: const Text('Aucune pierre à ce nom.'),
                    )
                  : ListView(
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
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
