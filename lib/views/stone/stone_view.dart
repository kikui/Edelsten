import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/models/user.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/stone_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class StoneView extends StatelessWidget {
  const StoneView({super.key, required this.uuidStone});

  final String uuidStone;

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
              : _StoneSheet(stone: stone, model: model),
          floatingActionButton: stone == null
              ? null
              : FloatButton(
                  route: RoutesNames.comments,
                  icon: Icons.chat,
                  tooltip: 'Commentaires',
                  color: const Color.fromRGBO(158, 158, 158, 0.5),
                  argument: stone,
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
  const _StoneSheet({required this.stone, required this.model});

  final Stone stone;
  final StoneModel model;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return DefaultTabController(
      length: 3,
      child: SlidingPanel(
        minHeight: height / 1.7,
        maxHeight: height * 3 / 4,
        header: _tabBar(context),
        panel: TabBarView(
          children: [
            OverviewStoneWidget(stone: stone),
            HistoriesStoneWidget(histories: stone.histories),
            PicturesStoneWidget(pictures: stone.pictures),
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
      labelStyle: const TextStyle(fontSize: 18),
      isScrollable: true,
      tabAlignment: TabAlignment.center,
      tabs: const [
        Tab(text: 'Résumé'),
        Tab(text: 'Histoires'),
        Tab(text: 'Photos'),
      ],
    );
  }

  Widget _background(BuildContext context) {
    final connected = context.watch<User?>() != null;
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
              action: !connected
                  ? null
                  : FavoryButton(
                      isFavory: model.isFavory,
                      onPressed: model.toggleFavory,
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
