import 'package:edelsten/core/models/user.dart';
import 'package:edelsten/core/services/authentication_service.dart';
import 'package:edelsten/firebase_setup.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/routes/app_router.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await setupFirebase();
  setupLocator();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamProvider<User?>(
      initialData: null,
      create: (_) => locator<AuthenticationService>().userStream,
      child: MaterialApp(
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
      ),
    );
  }
}
