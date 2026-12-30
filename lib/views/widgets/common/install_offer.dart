import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/app_install.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:material_ui/material_ui.dart';

/// Ce que dit le bouton qui appelle [installApp].
String installLabel(InstallWay way) => way == InstallWay.shareMenu
    ? 'Mettre sur l’écran d’accueil'
    : 'Installer l’appli';

/// Laisse le navigateur installer l'appli, ou explique comment le faire.
Future<void> installApp(BuildContext context) async {
  final install = locator<AppInstall>();
  // Rien à attendre avant : le navigateur refuserait.
  if (install.value == InstallWay.button) return install.ask();
  final save = await showDialog<bool>(
    context: context,
    builder: (context) => const _Steps(),
  );
  if (save == true && context.mounted) {
    await Navigator.pushNamed(context, RoutesNames.backup);
  }
}

/// Sur l'accueil : une ligne, seulement là où l'appli peut s'installer et ne
/// l'est pas, jusqu'à ce qu'on la masque. « À propos » le propose toujours.
class InstallOffer extends StatefulWidget {
  const InstallOffer({super.key});

  @override
  State<InstallOffer> createState() => _InstallOfferState();
}

class _InstallOfferState extends State<InstallOffer> {
  final UserRepository _user = locator<UserRepository>();

  // Masquée tant qu'on ne sait pas : elle ne doit pas passer en coup de vent.
  bool _hidden = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var hidden = false;
    try {
      hidden = await _user.isInstallHidden();
    } catch (_) {}
    if (mounted) setState(() => _hidden = hidden);
  }

  Future<void> _hide() async {
    setState(() => _hidden = true);
    try {
      await _user.hideInstall();
    } catch (_) {
      // Sans stockage, elle reviendra à la prochaine visite.
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: locator<AppInstall>(),
    builder: (context, way, _) {
      if (_hidden || way == InstallWay.none) return const SizedBox.shrink();
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(14),
              ),
              icon: const Icon(Icons.add_to_home_screen),
              label: Text(installLabel(way)),
              onPressed: () => installApp(context),
            ),
          ),
          IconButton(
            tooltip: 'Ne plus proposer d’installer',
            icon: const Icon(Icons.close, color: Colors.white),
            onPressed: _hide,
          ),
        ],
      );
    },
  );
}

/// La marche à suivre sur iPhone et iPad. L'appli installée y a son propre
/// stockage, vide au départ : le dire avant.
class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Mettre Edelsten sur l’écran d’accueil'),
    content: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '1. Touche Partager '),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Icon(Icons.ios_share, size: 20),
              ),
              TextSpan(
                text:
                    ' dans la barre du navigateur. Tu ne le vois pas ? '
                    'Il est dans le menu « ··· ».',
              ),
            ],
          ),
        ),
        Text('2. Fais défiler, puis touche « Sur l’écran d’accueil ».'),
        Text('3. Touche « Ajouter ».'),
        Text(
          'L’appli installée démarre vide : tes notes, tes favoris et «\u00a0Mes '
          'ressentis\u00a0» restent dans ce navigateur. Pour emporter tes notes et '
          'tes favoris, sauve-les d’abord dans un fichier.',
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Sauver mes notes'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Compris'),
      ),
    ],
  );
}
