import 'package:edelsten/core/models/chakra.dart';
import 'package:edelsten/core/models/feeling_word.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/feeling_search_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Chercher une pierre par effet ressenti : un mot de la liste commune ou un
/// chakra, puis les pierres où le plus de personnes l'ont choisi.
class FeelingSearchView extends StatefulWidget {
  const FeelingSearchView({super.key});

  @override
  State<FeelingSearchView> createState() => _FeelingSearchViewState();
}

class _FeelingSearchViewState extends State<FeelingSearchView> {
  static const double _maxWidth = 480;

  /// Ce qui répond au choix : la première pierre, ou qu'il n'y en a pas.
  final GlobalKey _answer = GlobalKey();

  /// Avec un grand texte, les mots remplissent l'écran : sans défiler, choisir
  /// semblerait ne rien faire.
  void _showAnswer() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final answer = _answer.currentContext;
      if (answer == null) return;
      Scrollable.ensureVisible(
        answer,
        duration: const Duration(milliseconds: 300),
        // Ne bouge pas si la réponse se voit déjà.
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBackground(
        child: Column(
          children: [
            const PageHeader(),
            Expanded(
              child: SafeArea(
                top: false,
                child: NarrowPage(
                  maxWidth: _maxWidth,
                  child: BaseView<FeelingSearchModel>(
                    onModelReady: (model) => model.load(),
                    onReturn: (model) => model.refresh(),
                    builder: (context, model, child) => ListView(
                      padding: readablePadding(
                        context,
                        const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        maxWidth: _maxWidth,
                      ),
                      children: _content(context, model),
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

  List<Widget> _content(BuildContext context, FeelingSearchModel model) {
    if (model.state == ViewState.busy) {
      return const [Loading()];
    }
    if (model.failed) {
      return [
        RetryMessage(
          'Ressentis indisponibles.',
          online: !model.isSample,
          onRetry: model.load,
        ),
      ];
    }
    final word = model.word;
    final chakra = model.chakra;
    final cards = [
      for (final result in model.results)
        StoneTrendCard(
          key: ValueKey(result.stone.id),
          trend: result,
          onTap: () => _open(context, result.stone.id),
        ),
      for (final result in model.chakraResults)
        StoneChakraCard(
          key: ValueKey(result.stone.id),
          result: result,
          onTap: () => _open(context, result.stone.id),
        ),
    ];
    return [
      // D'un seul tenant : la première réponse existe dès qu'on touche un mot,
      // même loin sous l'écran.
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Heading(
            'Que veux-tu ressentir ?',
            textAlign: TextAlign.center,
            style: Heading.page,
          ),
          const SizedBox(height: 12),
          _chips([
            for (final value in FeelingWord.values)
              _chip(value.label, word == value, () => model.toggle(value)),
          ]),
          const SizedBox(height: 16),
          const Heading(
            'Ou sur quel chakra agir ?',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          _chips([
            for (final value in Chakra.values)
              _chip(
                value.label,
                chakra == value,
                () => model.toggleChakra(value),
              ),
          ]),
          const SizedBox(height: 16),
          if (word == null && chakra == null)
            const Text(
              'Choisis un mot ou un chakra : les pierres où le plus de '
              'personnes le citent viennent d’abord.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Palette.soft),
            )
          else if (cards.isEmpty)
            MessageText(
              word != null
                  ? 'Personne n’a encore choisi « ${word.label} ».'
                  : 'Personne n’a encore cité le chakra « ${chakra!.label} ».',
              key: _answer,
            )
          else ...[
            Heading(
              '${cards.length} ${cards.length > 1 ? 'pierres' : 'pierre'} pour '
              '${word != null ? '« ${word.label} »' : 'le chakra « ${chakra!.label} »'}',
            ),
            const SizedBox(height: 10),
            KeyedSubtree(key: _answer, child: cards.first),
          ],
        ],
      ),
      ...cards.skip(1),
      const SizedBox(height: 8),
      CommunityNotice(isSample: model.isSample),
    ];
  }

  void _open(BuildContext context, String stoneId) =>
      Navigator.pushNamed(context, RoutesNames.stone(stoneId));

  Widget _chips(List<Widget> chips) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: chips,
  );

  Widget _chip(String label, bool selected, VoidCallback toggle) {
    const dark = Color(0xFF10213B);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        toggle();
        _showAnswer();
      },
      // Sur le fond bleu nuit : clair une fois choisi.
      backgroundColor: dark,
      selectedColor: Colors.white,
      checkmarkColor: dark,
      labelStyle: TextStyle(color: selected ? dark : Colors.white),
    );
  }
}
