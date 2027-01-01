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

class _StoneSheet extends StatefulWidget {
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
  State<_StoneSheet> createState() => _StoneSheetState();
}

class _StoneSheetState extends State<_StoneSheet> {
  /// Les onglets passent d'une présentation à l'autre sans être refaits : coucher
  /// son téléphone ne fait ni perdre sa place dans le texte, ni rien relire.
  final _tabsKey = GlobalKey();

  Stone get stone => widget.stone;
  StoneModel get model => widget.model;

  @override
  Widget build(BuildContext context) {
    final low = isLowScreen(context);
    final size = MediaQuery.sizeOf(context);
    // Au-dessus des deux présentations : l'onglet choisi reste choisi quand la
    // fenêtre change de taille.
    return DefaultTabController(
      length: 5,
      child: isWideScreen(context) || low
          ? SideBySide(
              picture: low ? _lowPicture(context) : _besideText(),
              header: _tabBar(context, SideBySide.panelWidth(context)),
              panel: _tabs(context),
            )
          : SlidingPanel(
              minHeight: size.height / 1.7,
              maxHeight: size.height * 3 / 4,
              header: _tabBar(context, size.width),
              panel: _tabs(context),
              body: _background(context),
              caption: _caption(),
            ),
    );
  }

  /// Flutter fait glisser les onglets vers une place en pixels, et la garde si
  /// la largeur change en route : la fiche finirait sur un autre onglet. Changer
  /// de parent, par cette clé, les remet aussitôt sur l'onglet choisi.
  Widget _tabs(BuildContext context) => KeyedSubtree(
    key: ValueKey(MediaQuery.sizeOf(context).width),
    child: TabBarView(
      key: _tabsKey,
      children: [
        FeelingsStoneWidget(
          stoneId: stone.id,
          stoneTitle: stone.title,
          model: widget.feelings,
          onOpenStone: widget.onOpenStone,
        ),
        OverviewStoneWidget(
          stone: stone,
          others: model.others,
          corrections: widget.corrections,
          onOpenSimilar: widget.onOpenSimilar,
        ),
        HistoriesStoneWidget(stone: stone),
        PicturesStoneWidget(stone: stone, corrections: widget.corrections),
        SourcesStoneWidget(stone: stone),
      ],
    ),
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

  /// Sur un téléphone couché : le nom sur la photo, comme debout.
  Widget _lowPicture(BuildContext context) {
    final edges = MediaQuery.paddingOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        _background(context),
        _caption(
          overviewSize: 16,
          padding: EdgeInsets.fromLTRB(
            edges.left + 16,
            32,
            16,
            edges.bottom + 12,
          ),
        ),
      ],
    );
  }

  Widget _caption({
    double overviewSize = 20,
    EdgeInsets padding = const EdgeInsets.fromLTRB(
      20,
      32,
      20,
      SlidingPanel.radius + 10,
    ),
  }) => Column(
    children: [
      _header(),
      Expanded(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: _name(
            veiled: true,
            overviewSize: overviewSize,
            padding: padding,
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
          onPressed: widget.onCompare,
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

  Widget _name({
    required bool veiled,
    required EdgeInsets padding,
    double overviewSize = 20,
  }) => SizedBox(
    width: double.infinity,
    child: Semantics(
      header: true,
      child: PhotoCaption(
        title: stone.title,
        overview: stone.overview,
        titleSize: 30,
        overviewSize: overviewSize,
        overviewLines: 3,
        centered: true,
        veiled: veiled,
        padding: padding,
      ),
    ),
  );
}
