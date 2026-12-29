import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:material_ui/material_ui.dart';

/// Barre de recherche : un appui l'ouvre, la croix l'efface et la referme.
class SearchWidget extends StatelessWidget {
  const SearchWidget({super.key, required this.model});

  final StoneListModel model;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              IconButton(
                tooltip: model.searching ? 'Fermer la recherche' : 'Rechercher',
                icon: Icon(model.searching ? Icons.close : Icons.search),
                onPressed: model.toggleSearch,
              ),
              Expanded(
                child: model.searching
                    ? TextField(
                        controller: model.filter,
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Nom de la pierre...',
                          border: InputBorder.none,
                        ),
                      )
                    : InkWell(
                        onTap: model.toggleSearch,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Text('Chercher une pierre'),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
