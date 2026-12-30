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
              ? const Center(child: CircularProgressIndicator())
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
            child: Center(child: MessageText('Cette pierre est introuvable.')),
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
      ),
    );
  }

  Widget _tabBar(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    return TabBar(
      unselectedLabelColor: Colors.white,
      labelColor: accent,
      indicatorColor: accent,
      dividerColor: Colors.transparent,
      // Cinq onglets, tous visibles même sur un petit téléphone.
      labelStyle: const TextStyle(fontSize: 13),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      tabs: const [
        Tab(text: 'Ressentis'),
        Tab(text: 'Résumé'),
        Tab(text: 'Histoires'),
        Tab(text: 'Photos'),
        Tab(text: 'Sources'),
      ],
    );
  }

  Widget _background(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: primary),
        StoneImage(stone.defaultPicture),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [primary.withValues(alpha: 0), primary],
            ),
          ),
        ),
        Column(
          children: [
            PageHeader(
              action: Row(
                children: [
                  StoneNotesButton(stone: stone),
                  ShareButton(stoneId: stone.id),
                  FavoryButton(
                    isFavory: model.isFavory,
                    onPressed: model.toggleFavory,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              stone.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 30,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                stone.overview,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 20),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
