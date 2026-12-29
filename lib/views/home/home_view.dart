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

  Future<void> _open(
    BuildContext context,
    HomeModel model,
    String route, [
    Object? arguments,
  ]) async {
    await Navigator.pushNamed(context, route, arguments: arguments);
    await model.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: BaseView<HomeModel>(
                onModelReady: (model) => model.load(),
                builder: (context, model, child) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          // Petit : les tendances doivent se voir sans défiler.
                          const SizedBox(height: 72, child: LogoWidget()),
                          const SizedBox(height: 16),
                          const Text(
                            'Ce que les pierres nous font ressentir',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white, fontSize: 20),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Choisis une pierre, dis ton ressenti, et vote '
                            '« pareil pour moi » sur ceux des autres.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 28),
                          ..._trends(context, model),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                      child: ButtonWidget(
                        color: const Color(0xFF071938),
                        text: 'Ouvrir le grimoire',
                        onPressed: () =>
                            _open(context, model, RoutesNames.stones),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _trends(BuildContext context, HomeModel model) {
    if (model.state == ViewState.busy) {
      return const [Center(child: CircularProgressIndicator())];
    }
    if (model.failed) {
      return [
        const MessageText('Tendances indisponibles.'),
        Center(
          child: TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: model.load,
            child: const Text('Réessayer'),
          ),
        ),
      ];
    }
    if (model.trends.isEmpty) {
      return const [
        MessageText('Pas encore de tendance. Dis le premier ressenti !'),
      ];
    }
    return [
      const Text(
        'Les ressentis les plus partagés',
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 10),
      for (final trend in model.trends)
        HomeTrendCard(
          key: ValueKey(trend.stone.id),
          trend: trend,
          onTap: () => _open(context, model, RoutesNames.stone, trend.stone),
        ),
      Text(
        [
          if (model.isSample) 'Communauté d’exemple : ressentis inventés.',
          'Des impressions personnelles, pas des conseils de santé.',
        ].join('\n'),
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white70, fontSize: 12),
      ),
    ];
  }
}

/// Une pierre et son ressenti le plus partagé ; ouvre sa fiche.
class HomeTrendCard extends StatelessWidget {
  const HomeTrendCard({super.key, required this.trend, required this.onTap});

  final HomeTrend trend;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFF10213B),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        // Lue d'un bloc : la pierre, son mot, combien de personnes.
        child: MergeSemantics(
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox.square(
                        dimension: 64,
                        child: StoneImage(trend.stone.defaultPicture),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            trend.stone.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(height: 4),
                          TrendBar(trend: trend.top, total: trend.people),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
