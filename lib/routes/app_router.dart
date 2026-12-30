import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/about/about.dart';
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
    if (stoneId != null) return StoneView(uuidStone: stoneId);
    // Sur le web, recharger la page perd les arguments : retour à toutes les
    // notes.
    final arguments = settings.arguments;
    final stone = arguments is Stone ? arguments : null;
    return switch (settings.name) {
      RoutesNames.notes => NotesView(stone: stone),
      RoutesNames.home => const HomeView(),
      RoutesNames.stones => const StonesView(),
      RoutesNames.feelings => const FeelingSearchView(),
      RoutesNames.myFeelings => const MyFeelingsView(),
      RoutesNames.about => const AboutView(),
      RoutesNames.favoritesStones => const StonesFavoritesView(),
      _ => Scaffold(
        body: Center(child: Text('Page introuvable : ${settings.name}')),
      ),
    };
  }
}
