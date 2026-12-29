import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LogoPage(
        children: [
          ButtonWidget(
            color: const Color(0xFF071938),
            text: 'Se connecter',
            onPressed: () => Navigator.pushNamed(context, RoutesNames.login),
          ),
          ButtonWidget(
            color: const Color(0xFFB8C8E3),
            textColor: const Color(0xFF071938),
            text: "S'inscrire",
            onPressed: () => Navigator.pushNamed(context, RoutesNames.register),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, RoutesNames.stones),
            child: const Text(
              "Continuer en tant qu'utilisateur",
              style: TextStyle(color: Color(0xFFABAFB2)),
            ),
          ),
        ],
      ),
    );
  }
}
