import 'package:edelsten/firebase_setup.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/routes/app_router.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  setupLocator(feelingRepository: onlineFeelings());
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Edelsten',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF182132),
          primary: const Color(0xFF182132),
          secondary: const Color(0xFFB61D4F),
        ),
      ),
      initialRoute: RoutesNames.home,
      onGenerateRoute: AppRouter.generateRoute,
      navigatorObservers: [routeObserver],
    );
  }
}
