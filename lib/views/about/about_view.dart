import 'package:edelsten/core/licenses.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/services/app_install.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Ce que l'appli publie, garde et montre, et d'où viennent ses contenus. À
/// relire dès que l'un des quatre change : ce sont des promesses.
class AboutView extends StatelessWidget {
  const AboutView({super.key});

  static const double _maxWidth = 640;

  @override
  Widget build(BuildContext context) {
    // Avec la communauté d'exemple, rien ne quitte l'appareil.
    final isSample = locator<FeelingRepository>().isSample;
    return Scaffold(
      body: GradientBackground(
        child: Column(
          children: [
            const PageHeader(),
            const Heading(
              'À propos',
              textAlign: TextAlign.center,
              style: Heading.page,
            ),
            Expanded(
              child: NarrowPage(
                maxWidth: _maxWidth,
                // Pas une liste paresseuse : la page est courte, et un
                // lecteur d'écran doit en trouver tous les titres.
                child: SingleChildScrollView(
                  padding: readablePadding(
                    context,
                    const EdgeInsets.all(20),
                    maxWidth: _maxWidth,
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _Paragraph(
                          'Edelsten est le grimoire des pierres et de ce '
                          'qu’elles nous font ressentir. Sans publicité ni '
                          'mesure d’audience.',
                        ),
                        const _Install(),
                        ..._published(isSample),
                        ..._kept(context, isSample),
                        ..._erase(context, isSample),
                        ..._moderation(),
                        ..._origins(context),
                        const SizedBox(height: 24),
                        CommunityNotice(isSample: isSample),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static List<Widget> _published(bool isSample) => [
    const _Title('Ce qui est publié'),
    if (isSample)
      const _Paragraph(
        'Rien pour l’instant. La communauté de cette version est un exemple '
        'inventé : ce que tu écris, tes votes et tes signalements restent sur '
        'cet appareil.',
      )
    else ...const [
      _Paragraph(
        'Tes ressentis et ce que tu proposes pour une fiche : tout le monde '
        'les voit, avec ton pseudo et la date.',
      ),
      _Paragraph(
        'Tes « pareil pour moi », tes approbations et tes signalements : les '
        'autres n’en voient que l’effet, jamais qu’ils viennent de toi.',
      ),
      _Paragraph(
        'Les pierres que tu demandes : leur nom et le nombre de personnes qui '
        'les veulent, jamais que tu en fais partie.',
      ),
      _Paragraph(
        'Pas d’inscription : un compte anonyme, sans nom ni mail, est créé la '
        'première fois que tu écris, votes ou signales. Il relie tout ce que '
        'tu fais ici, sans que les autres le voient. Ces données sont gardées '
        'chez Firebase, un service de Google.',
      ),
    ],
  ];

  static List<Widget> _kept(BuildContext context, bool isSample) => [
    const _Title('Ce qui reste sur ton appareil'),
    const _Paragraph(
      'Tes notes et tes favoris : l’appli ne les envoie jamais d’elle-même. Une '
      'note ne part que si tu touches « Partager la note », là où tu choisis de '
      'l’envoyer ou de la coller. Pour les avoir sur un autre appareil, '
      'sauve-les dans un fichier et reprends-le là-bas.',
    ),
    const _Paragraph(
      'Ton dernier pseudo, pour te le proposer la fois suivante. Il ne part '
      'qu’avec un texte que tu publies.',
    ),
    if (!isSample) ...const [
      _Paragraph(
        'La liste des pierres que tu demandes, pour te dire sur l’accueil quand '
        'l’une d’elles entre dans le grimoire.',
      ),
      _Paragraph(
        'L’offre gratuite qui fait vivre la communauté a une limite par jour. '
        'Une fois atteinte, on ne peut plus rien lire ni publier avant le '
        'lendemain : l’appli dit quand revenir.',
      ),
      _Paragraph(
        'Ce que tu voulais publier à ce moment-là reste en brouillon sur cet '
        'appareil, jusqu’à ce que tu le publies ou l’effaces.',
      ),
    ],
    const _Paragraph(
      'La version web elle-même, avec ses fiches et les photos déjà vues : '
      'après une première visite, elle s’ouvre sans réseau. Ce que partage la '
      'communauté en ligne n’est pas gardé.',
    ),
    const _Paragraph(
      'La version web peut charger son moteur d’affichage et sa police depuis '
      'les serveurs de Google. Les photos proposées par la communauté viennent '
      'de ceux de Wikimedia Commons.',
    ),
    const SizedBox(height: 12),
    _Action(
      icon: Icons.save_alt,
      label: 'Sauver ou reprendre mes notes et mes favoris',
      onPressed: () => Navigator.pushNamed(context, RoutesNames.backup),
    ),
  ];

  static List<Widget> _erase(BuildContext context, bool isSample) => [
    const _Title('Tout effacer'),
    const _Paragraph(
      '1. Dans « Mes ressentis », « Tout effacer » supprime ce que tu as écrit '
      'ou proposé, et retire tes votes, tes approbations et tes demandes de '
      'pierres.',
    ),
    const _Paragraph(
      '2. Ensuite, vide les données de l’appli dans les réglages du téléphone, '
      'ou celles du site dans ton navigateur : tes notes, tes favoris, ton '
      'pseudo et tes brouillons partent aussi, sans retour possible. Un fichier où tu les as '
      'sauvés reste, lui, là où tu l’as rangé.',
    ),
    if (!isSample) ...const [
      _Paragraph(
        'Garde cet ordre : une fois ces données vidées, tu ne peux plus '
        'supprimer ce que tu as publié.',
      ),
      _Paragraph(
        'Restent en ligne le compte anonyme et tes signalements, sans ton '
        'pseudo. Ceux qui ont voté « pareil pour moi » sur ton ressenti '
        'comptent encore dans les tendances, et une pierre que tu as demandée '
        'reste si d’autres la veulent.',
      ),
    ],
    const SizedBox(height: 12),
    _Action(
      icon: Icons.person_outline,
      label: 'Ouvrir « Mes ressentis »',
      onPressed: () => Navigator.pushNamed(context, RoutesNames.myFeelings),
    ),
  ];

  static List<Widget> _moderation() => const [
    _Title('La modération'),
    _Paragraph('Personne ne relit : la communauté se gère elle-même.'),
    _Paragraph(
      'Un filtre refuse de publier les insultes, les adresses mail, les liens '
      'et les numéros de téléphone. Une correction doit citer un site de '
      'référence, comme Wikipédia ou Mindat ; une photo doit venir de '
      'Wikimedia Commons, sous licence libre.',
    ),
    _Paragraph(
      '« Signaler » fait disparaître un texte, une photo ou une demande pour toi, et pour '
      'tout le monde après ${Feeling.maxReports} signalements de personnes '
      'différentes. Seuls la voient encore la personne qui l’a publiée, ou '
      'celles qui demandent cette pierre.',
    ),
    _Paragraph(
      'Ce qu’on propose pour une fiche la rejoint à '
      '${Correction.minApprovals} approbations, sans rien y remplacer. Un autre '
      'nom approuvé sert aussi à la recherche.',
    ),
  ];

  static List<Widget> _origins(BuildContext context) => [
    const _Title('Les textes et les photos'),
    const _Paragraph(
      'Les fiches sont rédigées d’après Wikipédia et le Wiktionnaire, et se '
      'partagent sous licence CC BY-SA 4.0. L’onglet « Sources » de chacune '
      'cite les pages lues.',
    ),
    const _Paragraph(
      'Les photos viennent de Wikimedia Commons. L’onglet « Photos » donne '
      'l’auteur et la licence de chacune. Les listes en montrent une version '
      'réduite, sous la même licence.',
    ),
    const _Paragraph(
      'Les phrases du jour sont du domaine public, lues sur Wikisource : leur '
      'auteur ouvre la page.',
    ),
    const _Paragraph('Lire les licences :'),
    Wrap(
      spacing: 20,
      children: [
        for (final MapEntry(key: name, value: url) in licenseUrls.entries)
          LinkLine(label: name, url: url),
      ],
    ),
    const SizedBox(height: 12),
    _Action(
      icon: Icons.code,
      label: 'Logiciels utilisés et leurs licences',
      onPressed: () =>
          showLicensePage(context: context, applicationName: 'Edelsten'),
    ),
  ];
}

/// Rien si l'appli est déjà installée, ou ne peut pas l'être d'ici.
class _Install extends StatelessWidget {
  const _Install();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: locator<AppInstall>(),
    builder: (context, way, _) => way == InstallWay.none
        ? const SizedBox.shrink()
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Title('L’avoir comme une appli'),
              const _Paragraph(
                'Edelsten peut avoir son icône et s’ouvrir en plein écran, '
                'sans passer par le navigateur.',
              ),
              const SizedBox(height: 12),
              _Action(
                icon: Icons.add_to_home_screen,
                label: installLabel(way),
                onPressed: () => installApp(context),
              ),
            ],
          ),
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
  );
}

class _Paragraph extends StatelessWidget {
  const _Paragraph(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(text, style: const TextStyle(color: Colors.white, height: 1.4)),
  );
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      side: const BorderSide(color: Colors.white54),
      padding: const EdgeInsets.all(14),
    ),
    icon: Icon(icon),
    label: Text(label),
    onPressed: onPressed,
  );
}
