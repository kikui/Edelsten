import 'package:edelsten/core/models/stone_filters.dart';
import 'package:edelsten/core/viewmodels/stones_model.dart';
import 'package:edelsten/routes/open_stone.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/note/note.dart';
import 'package:edelsten/views/stone/stones_favorites.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

class StonesView extends StatefulWidget {
  const StonesView({super.key});

  @override
  State<StonesView> createState() => _StonesViewState();
}

class _StonesViewState extends State<StonesView> {
  static const List<Widget> _pages = [
    StonesListView(),
    NotesView(canGoBack: false),
    StonesFavoritesView(),
  ];

  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Scaffold(
        body: _pages[_selectedIndex],
        // Au clavier, avant le contenu : sinon il faudrait passer chaque pierre
        // et son favori pour changer d'onglet.
        bottomNavigationBar: FocusTraversalOrder(
          order: const NumericFocusOrder(0),
          child: BottomNavigationBar(
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.menu), label: 'Pierres'),
              BottomNavigationBarItem(icon: Icon(Icons.book), label: 'Notes'),
              BottomNavigationBarItem(
                icon: Icon(Icons.favorite),
                label: 'Favoris',
              ),
            ],
            type: BottomNavigationBarType.fixed,
            backgroundColor: colors.primary,
            selectedItemColor: colors.secondary,
            unselectedItemColor: Colors.white,
            currentIndex: _selectedIndex,
            onTap: (index) => setState(() => _selectedIndex = index),
          ),
        ),
      ),
    );
  }
}

class StonesListView extends StatelessWidget {
  const StonesListView({super.key, this.filters, this.opened = const []});

  /// Les filtres déjà choisis, pour une liste ouverte depuis une fiche : une
  /// page à elle, avec sa flèche de retour. Null : l'onglet du grimoire.
  final StoneFilters? filters;

  /// Les pierres dont la fiche est ouverte dessous.
  final List<String> opened;

  @override
  Widget build(BuildContext context) {
    return StoneListPage<StonesModel>(
      title: 'Pierres',
      filters: filters,
      emptyMessage: 'Aucune pierre dans le catalogue.',
      onNotFound: (context, name) =>
          Navigator.pushNamed(context, RoutesNames.requests, arguments: name),
      builder: (model) => StonesListViewWidget(
        stones: model.visibleStones,
        model: model,
        onOpen: (id) => openStone(context, id, opened),
      ),
    );
  }
}
