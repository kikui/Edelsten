import 'package:edelsten/core/models/user.dart';
import 'package:edelsten/core/viewmodels/stones_model.dart';
import 'package:edelsten/views/in_coming_view.dart';
import 'package:edelsten/views/parameter_view.dart';
import 'package:edelsten/views/stone/stones_favorites.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class StonesView extends StatefulWidget {
  const StonesView({super.key});

  @override
  State<StonesView> createState() => _StonesViewState();
}

class _StonesViewState extends State<StonesView> {
  static const List<Widget> _pages = [
    StonesListView(),
    InComingView(),
    StonesFavoritesView(),
    ParameterView(),
  ];

  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final connected = context.watch<User?>() != null;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: _pages[_selectedIndex],
      bottomNavigationBar: !connected
          ? null
          : BottomNavigationBar(
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.menu),
                  label: 'Pierres',
                ),
                BottomNavigationBarItem(icon: Icon(Icons.book), label: 'Notes'),
                BottomNavigationBarItem(
                  icon: Icon(Icons.favorite),
                  label: 'Favoris',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.settings),
                  label: 'Paramètres',
                ),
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
      emptyMessage: 'Aucune pierre dans le catalogue.',
      builder: (model) =>
          StonesListViewWidget(stones: model.visibleStones, model: model),
    );
  }
}
