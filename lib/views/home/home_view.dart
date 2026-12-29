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
            text: 'Ouvrir le grimoire',
            onPressed: () => Navigator.pushNamed(context, RoutesNames.stones),
          ),
        ],
      ),
    );
  }
}
