import 'package:edelsten/core/repositories/firebase_correction_repository.dart';
import 'package:edelsten/core/repositories/firebase_feeling_repository.dart';
import 'package:edelsten/core/repositories/firebase_request_repository.dart';
import 'package:edelsten/core/services/app_install.dart';
import 'package:edelsten/core/services/daily_quota.dart';
import 'package:edelsten/core/services/lacking_pictures.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/firebase_setup.dart';
import 'package:edelsten/french_localizations.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/routes/app_router.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/common/keyboard_support.dart';
import 'package:edelsten/views/widgets/common/palette.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final network = NetworkStatus.ofDevice();
  final quota = DailyQuota();
  final online = onlineConnection(network: network, quota: quota);
  setupLocator(
    networkStatus: network,
    lackingPictures: LackingPictures.ofDevice(network),
    appInstall: AppInstall.ofDevice(),
    dailyQuota: quota,
    feelingRepository: online == null
        ? null
        : FirebaseFeelingRepository(online),
    correctionRepository: online == null
        ? null
        : FirebaseCorrectionRepository(online),
    requestRepository: online == null
        ? null
        : FirebaseRequestRepository(online),
  );
  runApp(const MyApp());
  // Sur le web, Flutter attend sinon qu'on trouve un bouton caché, en anglais,
  // avant de parler aux lecteurs d'écran.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Edelsten',
      // Ce que Flutter dit lui-même (« onglet 1 sur 5 », « fermer ») aussi.
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: frenchDelegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Palette.night,
          primary: Palette.night,
          secondary: Palette.rose,
          onSecondary: Palette.night,
        ),
      ),
      initialRoute: RoutesNames.home,
      onGenerateRoute: AppRouter.generateRoute,
      navigatorObservers: [routeObserver],
      scrollBehavior: const KeyboardScrollBehavior(),
      builder: (context, child) => KeyboardSupport(child: child!),
    );
  }
}
