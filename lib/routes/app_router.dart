import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/comment/comment.dart';
import 'package:edelsten/views/home/home.dart';
import 'package:edelsten/views/in_coming_view.dart';
import 'package:edelsten/views/login/login.dart';
import 'package:edelsten/views/register/register.dart';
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
    // Sur le web, recharger la page perd les arguments : retour à la liste.
    final arguments = settings.arguments;
    final stone = arguments is Stone ? arguments : null;
    return switch (settings.name) {
      RoutesNames.inComing => const InComingView(),
      RoutesNames.home => const HomeView(),
      RoutesNames.login => const LoginView(),
      RoutesNames.register => const RegisterView(),
      RoutesNames.stones => const StonesView(),
      RoutesNames.favoritesStones => const StonesFavoritesView(),
      RoutesNames.comments =>
        stone == null ? const StonesView() : CommentsView(uuidStone: stone.id),
      RoutesNames.stone =>
        stone == null ? const StonesView() : StoneView(uuidStone: stone.id),
      _ => Scaffold(
        body: Center(child: Text('Page introuvable : ${settings.name}')),
      ),
    };
  }
}
