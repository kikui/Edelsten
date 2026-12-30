import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/models/stone_filters.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/corrections_model.dart';
import 'package:edelsten/core/viewmodels/feelings_model.dart';
import 'package:edelsten/core/viewmodels/stone_model.dart';
import 'package:edelsten/routes/open_stone.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/stone/compare_view.dart';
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

  /// Avec celle-ci.
  List<String> get _opened => [...previous, uuidStone];

  void _openStone(BuildContext context, String stoneId) =>
      openStone(context, stoneId, _opened);

  Future<void> _compare(
    BuildContext context,
    Stone stone,
    StoneModel model,
    FeelingsModel feelings,
  ) async {
    final choices = model.others;
    final other = await pickStoneToCompare(context, choices);
    if (other == null || !context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CompareView(
          stone: stone,
          other: other,
          choices: choices,
          feelings: feelings,
          onOpenStone: (id) => _openStone(context, id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext sheetContext) {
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
                          onOpenSimilar: (filters) => Navigator.pushNamed(
                            context,
                            RoutesNames.stonesWith(filters),
                            arguments: _opened,
                          ),
                          // Le contexte de la fiche, pas celui d'un onglet :
                          // il dure autant qu'elle.
                          onCompare: () =>
                              _compare(sheetContext, stone, model, feelings),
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
    required this.onOpenSimilar,
    required this.onCompare,
  });

  final Stone stone;
  final StoneModel model;
  final FeelingsModel feelings;
  final CorrectionsModel corrections;
  final void Function(String stoneId) onOpenStone;
  final void Function(StoneFilters filters) onOpenSimilar;
  final VoidCallback onCompare;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // Au-dessus des deux présentations : l'onglet choisi reste choisi quand la
    // fenêtre change de taille.
    return DefaultTabController(
      length: 5,
      child: isWideScreen(context)
          ? SideBySide(
              picture: _besideText(),
              header: _tabBar(context, SideBySide.panelWidth(context)),
              panel: _tabs(),
            )
          : SlidingPanel(
              minHeight: size.height / 1.7,
              maxHeight: size.height * 3 / 4,
              header: _tabBar(context, size.width),
              panel: _tabs(),
              body: _background(context),
              caption: _caption(),
            ),
    );
  }

  Widget _tabs() => TabBarView(
    children: [
      FeelingsStoneWidget(
        stoneId: stone.id,
        stoneTitle: stone.title,
        model: feelings,
        onOpenStone: onOpenStone,
      ),
      OverviewStoneWidget(
        stone: stone,
        others: model.others,
        corrections: corrections,
        onOpenSimilar: onOpenSimilar,
      ),
      HistoriesStoneWidget(stone: stone),
      PicturesStoneWidget(stone: stone, corrections: corrections),
      SourcesStoneWidget(stone: stone),
    ],
  );

  Widget _tabBar(BuildContext context, double width) {
    final accent = Theme.of(context).colorScheme.secondary;
    // Cinq onglets, tous visibles même sur un petit téléphone ; en grand texte,
    // ils défilent plutôt que d'être coupés. 4,6 : la largeur de « Ressentis »
    // pour un texte de taille 1.
    const size = 13.0;
    final needed = MediaQuery.textScalerOf(context).scale(size) * 4.6 + 4;
    final scrolling = needed * 5 > width;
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
      _photo(BoxFit.cover),
    ],
  );

  Widget _photo(BoxFit fit) => StoneImage(
    stone.defaultPicture,
    fit: fit,
    missing: StoneImage(stone.thumbnail, fit: fit),
  );

  /// Sur un écran large : la photo entière, son nom dessous plutôt que dessus.
  Widget _besideText() => LayoutBuilder(
    builder: (context, space) => Column(
      children: [
        _header(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox.expand(child: _photo(BoxFit.contain)),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: space.maxHeight * 0.4),
          child: _name(
            veiled: false,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
          ),
        ),
      ],
    ),
  );

  Widget _caption() => Column(
    children: [
      _header(),
      Expanded(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: _name(
            veiled: true,
            padding: const EdgeInsets.fromLTRB(
              20,
              32,
              20,
              SlidingPanel.radius + 10,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _header() => PageHeader(
    action: Row(
      spacing: 4,
      children: [
        IconButton(
          tooltip: 'Comparer avec une autre pierre',
          style: PageHeader.button,
          icon: const Icon(Icons.compare_arrows, color: Colors.white, size: 30),
          onPressed: onCompare,
        ),
        StoneNotesButton(stone: stone),
        ShareButton(stoneId: stone.id),
        FavoryButton(
          stoneTitle: stone.title,
          isFavory: model.isFavory,
          onPressed: model.toggleFavory,
        ),
      ],
    ),
  );

  Widget _name({required bool veiled, required EdgeInsets padding}) => SizedBox(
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
        veiled: veiled,
        padding: padding,
      ),
    ),
  );
}
