import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/about/about.dart';
import 'package:edelsten/views/backup/backup.dart';
import 'package:edelsten/views/home/home.dart';
import 'package:edelsten/views/note/note.dart';
import 'package:edelsten/views/stone/stone.dart';
import 'package:material_ui/material_ui.dart';

class AppRouter {
  static Route<dynamic> generateRoute(RouteSettings settings) {
    return MaterialPageRoute(
      settings: settings,
      builder: (_) => _page(settings),
    );
  }

  static Widget _page(RouteSettings settings) {
    final stoneId = RoutesNames.stoneIdOf(settings.name);
    // Sur le web, recharger la page perd les arguments : les fiches d'avant ne
    // sont plus dessous, et les notes reviennent à toutes les notes.
    final arguments = settings.arguments;
    final opened = arguments is List<String> ? arguments : const <String>[];
    if (stoneId != null) return StoneView(uuidStone: stoneId, previous: opened);
    if (RoutesNames.filtersOf(settings.name) case final filters?) {
      return filters.count == 0
          ? const StonesView()
          : StonesListView(filters: filters, opened: opened);
    }
    final stone = arguments is Stone ? arguments : null;
    return switch (settings.name) {
      RoutesNames.notes => NotesView(stone: stone),
      RoutesNames.home => const HomeView(),
      RoutesNames.feelings => const FeelingSearchView(),
      RoutesNames.myFeelings => const MyFeelingsView(),
      RoutesNames.requests => StoneRequestsView(
        name: arguments is String ? arguments : '',
      ),
      RoutesNames.about => const AboutView(),
      RoutesNames.backup => const BackupView(),
      RoutesNames.favoritesStones => const StonesFavoritesView(),
      _ => Scaffold(
        body: Center(child: Text('Page introuvable : ${settings.name}')),
      ),
    };
  }
}
