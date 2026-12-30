import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/home_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// L'accueil présente l'appli par sa communauté : ce que les pierres font
/// ressentir au plus de monde, puis l'entrée du grimoire, toujours visible.
class HomeView extends StatelessWidget {
  const HomeView({super.key});

  static const double _maxWidth = 480;

  void _open(BuildContext context, String route) =>
      Navigator.pushNamed(context, route);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: NarrowPage(
            maxWidth: _maxWidth,
            child: BaseView<HomeModel>(
              onModelReady: (model) => model.load(),
              onReturn: (model) => model.refresh(),
              builder: (context, model, child) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView(
                      padding: readablePadding(
                        context,
                        const EdgeInsets.all(20),
                        maxWidth: _maxWidth,
                      ),
                      children: [
                        // Petit : les tendances doivent se voir sans défiler.
                        const SizedBox(height: 72, child: LogoWidget()),
                        const SizedBox(height: 16),
                        const Heading(
                          'Ce que les pierres nous font ressentir',
                          textAlign: TextAlign.center,
                          style: Heading.page,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Choisis une pierre, dis ton ressenti, et vote '
                          '«\u00a0pareil pour moi\u00a0» sur ceux des autres.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Palette.soft),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white54),
                            padding: const EdgeInsets.all(14),
                          ),
                          icon: const Icon(Icons.search),
                          label: const Text('Chercher par ressenti'),
                          onPressed: () => _open(context, RoutesNames.feelings),
                        ),
                        // Côte à côte pour laisser voir les tendances ;
                        // l'un sous l'autre si le texte est grand.
                        OverflowBar(
                          alignment: MainAxisAlignment.center,
                          overflowAlignment: OverflowBarAlignment.center,
                          children: [
                            _link(
                              context,
                              Icons.person_outline,
                              'Mes ressentis',
                              RoutesNames.myFeelings,
                            ),
                            _link(
                              context,
                              Icons.info_outline,
                              'À propos',
                              RoutesNames.about,
                            ),
                          ],
                        ),
                        const InstallOffer(),
                        const SizedBox(height: 12),
                        QuoteOfDay(
                          quote: model.quote,
                          onResume: model.loadQuote,
                        ),
                        ..._trends(context, model),
                        // Même si la communauté est illisible : elles sont
                        // livrées avec l'appli.
                        if (model.state != ViewState.busy)
                          NewStonesSection(
                            key: const PageStorageKey('new'),
                            stones: model.recent,
                          ),
                        const SizedBox(height: 16),
                        _link(
                          context,
                          Icons.playlist_add,
                          'Demander une pierre absente',
                          RoutesNames.requests,
                        ),
                        // Pas avant les tendances : la page, encore courte, les
                        // ferait lire même à qui ne descend pas. Une clé : le
                        // nombre de tendances peut changer au-dessus d'eux.
                        if (model.state != ViewState.busy) ...[
                          // Même panne que les tendances : un seul message.
                          if (!model.failed)
                            LatestFeelings(
                              key: const ValueKey('latest'),
                              notice: model.trends.isEmpty,
                            ),
                          const PendingCorrections(key: ValueKey('pending')),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: readablePadding(
                      context,
                      const EdgeInsets.fromLTRB(20, 10, 20, 10),
                      maxWidth: _maxWidth,
                    ),
                    child: ButtonWidget(
                      color: Theme.of(context).colorScheme.secondary,
                      textColor: Theme.of(context).colorScheme.onSecondary,
                      text: 'Ouvrir le grimoire',
                      onPressed: () => _open(context, RoutesNames.stones),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _link(
    BuildContext context,
    IconData icon,
    String label,
    String route,
  ) => TextButton.icon(
    style: TextButton.styleFrom(
      foregroundColor: Colors.white,
      padding: const EdgeInsets.all(14),
    ),
    icon: Icon(icon),
    label: Text(label),
    onPressed: () => _open(context, route),
  );

  List<Widget> _trends(BuildContext context, HomeModel model) {
    if (model.state == ViewState.busy) {
      return const [Loading()];
    }
    if (model.failed) {
      return [
        RetryMessage(
          'Tendances indisponibles.',
          online: !model.isSample,
          onRetry: model.load,
        ),
      ];
    }
    if (model.trends.isEmpty) {
      return const [MessageText('Pas encore de tendance. Dis ton ressenti !')];
    }
    return [
      const Heading('Les ressentis les plus partagés'),
      const SizedBox(height: 10),
      for (final trend in model.trends)
        StoneTrendCard(
          key: ValueKey(trend.stone.id),
          trend: trend,
          onTap: () => _open(context, RoutesNames.stone(trend.stone.id)),
        ),
      CommunityNotice(isSample: model.isSample),
    ];
  }
}
