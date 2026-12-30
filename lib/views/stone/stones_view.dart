import 'package:edelsten/core/viewmodels/stones_model.dart';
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
    return Scaffold(
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.menu), label: 'Pierres'),
          BottomNavigationBarItem(icon: Icon(Icons.book), label: 'Notes'),
          BottomNavigationBarItem(icon: Icon(Icons.favorite), label: 'Favoris'),
        ],
        type: BottomNavigationBarType.fixed,
        backgroundColor: colors.primary,
        selectedItemColor: colors.secondary,
        unselectedItemColor: Colors.white,
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
      ),
    );
  }
}

class StonesListView extends StatelessWidget {
  const StonesListView({super.key});

  @override
  Widget build(BuildContext context) {
    return StoneListPage<StonesModel>(
      title: 'Pierres',
      emptyMessage: 'Aucune pierre dans le catalogue.',
      builder: (model) =>
          StonesListViewWidget(stones: model.visibleStones, model: model),
    );
  }
}
