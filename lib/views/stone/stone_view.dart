import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/corrections_model.dart';
import 'package:edelsten/core/viewmodels/feelings_model.dart';
import 'package:edelsten/core/viewmodels/stone_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

class StoneView extends StatelessWidget {
  const StoneView({
    super.key,
    required this.uuidStone,
    this.previous = const [],
  });

  final String uuidStone;

  /// Les pierres des fiches ouvertes sous celle-ci, de proche en proche.
  final List<String> previous;

  /// Une pierre n'a qu'une fiche ouverte : y revenir plutôt que d'en empiler une
  /// seconde, dont les votes manqueraient à la première.
  void _openStone(BuildContext context, String stoneId) {
    if (previous.contains(stoneId)) {
      Navigator.popUntil(
        context,
        (open) =>
            open.isFirst ||
            RoutesNames.stoneIdOf(open.settings.name) == stoneId,
      );
    } else {
      Navigator.pushNamed(
        context,
        RoutesNames.stone(stoneId),
        arguments: [...previous, uuidStone],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseView<StoneModel>(
      onModelReady: (model) => model.getStone(uuidStone),
      builder: (context, model, child) {
        final stone = model.stone;
        return Scaffold(
          body: model.state == ViewState.busy
              ? const GradientBackground(child: Loading())
              : stone == null
              ? const _StoneNotFound()
              : BaseView<FeelingsModel>(
                  // Au-dessus des onglets : en changer ne relit rien.
                  onModelReady: (feelings) => feelings.load(stone.id),
                  builder: (context, feelings, child) =>
                      BaseView<CorrectionsModel>(
                        builder: (context, corrections, child) => _StoneSheet(
                          stone: stone,
                          model: model,
                          feelings: feelings,
                          corrections: corrections,
                          onOpenStone: (id) => _openStone(context, id),
                        ),
                      ),
                ),
        );
      },
    );
  }
}

class _StoneNotFound extends StatelessWidget {
  const _StoneNotFound();

  @override
  Widget build(BuildContext context) {
    return const GradientBackground(
      child: Column(
        children: [
          PageHeader(),
          Expanded(
            child: Center(
              child: MessageText('Cette pierre est introuvable.', header: true),
            ),
          ),
        ],
      ),
    );
  }
}

class _StoneSheet extends StatelessWidget {
  const _StoneSheet({
    required this.stone,
    required this.model,
    required this.feelings,
    required this.corrections,
    required this.onOpenStone,
  });

  final Stone stone;
  final StoneModel model;
  final FeelingsModel feelings;
  final CorrectionsModel corrections;
  final void Function(String stoneId) onOpenStone;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return DefaultTabController(
      length: 5,
      child: SlidingPanel(
        minHeight: height / 1.7,
        maxHeight: height * 3 / 4,
        header: _tabBar(context),
        panel: TabBarView(
          children: [
            FeelingsStoneWidget(
              stoneId: stone.id,
              stoneTitle: stone.title,
              model: feelings,
              onOpenStone: onOpenStone,
            ),
            OverviewStoneWidget(stone: stone, corrections: corrections),
            HistoriesStoneWidget(stone: stone),
            PicturesStoneWidget(stone: stone, corrections: corrections),
            SourcesStoneWidget(stone: stone),
          ],
        ),
        body: _background(context),
        caption: _caption(),
      ),
    );
  }

  Widget _tabBar(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    // Cinq onglets, tous visibles même sur un petit téléphone ; en grand texte,
    // ils défilent plutôt que d'être coupés. 4,6 : la largeur de « Ressentis »
    // pour un texte de taille 1.
    const size = 13.0;
    final needed = MediaQuery.textScalerOf(context).scale(size) * 4.6 + 4;
    final scrolling = needed * 5 > MediaQuery.sizeOf(context).width;
    return TabBar(
      unselectedLabelColor: Colors.white,
      labelColor: accent,
      indicatorColor: accent,
      dividerColor: Colors.transparent,
      isScrollable: scrolling,
      tabAlignment: scrolling ? TabAlignment.start : null,
      labelStyle: const TextStyle(fontSize: size),
      labelPadding: EdgeInsets.symmetric(horizontal: scrolling ? 14 : 2),
      tabs: const [
        Tab(text: 'Ressentis'),
        Tab(text: 'Résumé'),
        Tab(text: 'Histoires'),
        Tab(text: 'Photos'),
        Tab(text: 'Sources'),
      ],
    );
  }

  Widget _background(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ColoredBox(color: Theme.of(context).colorScheme.primary),
      // Hors connexion, la vignette vue dans la liste est souvent déjà là.
      StoneImage(stone.defaultPicture, missing: StoneImage(stone.thumbnail)),
    ],
  );

  Widget _caption() => Column(
    children: [
      PageHeader(
        action: Row(
          spacing: 4,
          children: [
            StoneNotesButton(stone: stone),
            ShareButton(stoneId: stone.id),
            FavoryButton(
              stoneTitle: stone.title,
              isFavory: model.isFavory,
              onPressed: model.toggleFavory,
            ),
          ],
        ),
      ),
      Expanded(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: double.infinity,
            child: Semantics(
              header: true,
              child: PhotoCaption(
                title: stone.title,
                overview: stone.overview,
                titleSize: 30,
                overviewSize: 20,
                overviewLines: 3,
                centered: true,
                padding: const EdgeInsets.fromLTRB(
                  20,
                  32,
                  20,
                  SlidingPanel.radius + 10,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
