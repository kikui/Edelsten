import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/name_search.dart';
import 'package:edelsten/views/widgets/common/fitting_label.dart';
import 'package:material_ui/material_ui.dart';

/// Choisir une pierre par son nom ; se ferme en rendant la pierre touchée.
class StonePickerView extends StatefulWidget {
  const StonePickerView({super.key, required this.stones});

  final List<Stone> stones;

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
        title: const Text('Choisir une pierre'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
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
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('Aucune pierre à ce nom.'),
                    )
                  : ListView(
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
