import 'package:edelsten/core/models/feeling_word.dart';
import 'package:edelsten/core/stone_ranking.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/feeling_search_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Chercher une pierre par effet ressenti : un mot de la liste commune, puis
/// les pierres où le plus de personnes l'ont choisi.
class FeelingSearchView extends StatefulWidget {
  const FeelingSearchView({super.key});

  @override
  State<FeelingSearchView> createState() => _FeelingSearchViewState();
}

class _FeelingSearchViewState extends State<FeelingSearchView> {
  static const double _maxWidth = 480;

  /// Ce qui répond au mot choisi : la première pierre, ou qu'il n'y en a pas.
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
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _maxWidth),
                    child: BaseView<FeelingSearchModel>(
                      onModelReady: (model) => model.load(),
                      builder: (context, model, child) => ListView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        children: _content(context, model),
                      ),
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
      return const [Center(child: CircularProgressIndicator())];
    }
    if (model.failed) {
      return [RetryMessage('Ressentis indisponibles.', onRetry: model.load)];
    }
    final word = model.word;
    final results = model.results;
    return [
      // D'un seul tenant : la première réponse existe dès qu'on touche un mot,
      // même loin sous l'écran.
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Que veux-tu ressentir ?',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 20),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in FeelingWord.values) _chip(model, value),
            ],
          ),
          const SizedBox(height: 16),
          if (word == null)
            const Text(
              'Choisis un mot : les pierres où le plus de personnes le '
              'ressentent viennent d’abord.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            )
          else if (results.isEmpty)
            MessageText(
              'Personne n’a encore choisi « ${word.label} ».',
              key: _answer,
            )
          else ...[
            Text(
              '${results.length} ${results.length > 1 ? 'pierres' : 'pierre'} '
              'pour « ${word.label} »',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            KeyedSubtree(
              key: _answer,
              child: _card(context, model, results.first),
            ),
          ],
        ],
      ),
      for (final result in results.skip(1)) _card(context, model, result),
      const SizedBox(height: 8),
      CommunityNotice(isSample: model.isSample),
    ];
  }

  Widget _card(
    BuildContext context,
    FeelingSearchModel model,
    StoneTrend result,
  ) {
    return StoneTrendCard(
      key: ValueKey(result.stone.id),
      trend: result,
      onTap: () async {
        await Navigator.pushNamed(
          context,
          RoutesNames.stone,
          arguments: result.stone,
        );
        await model.refresh();
      },
    );
  }

  Widget _chip(FeelingSearchModel model, FeelingWord value) {
    final selected = model.word == value;
    const dark = Color(0xFF10213B);
    return ChoiceChip(
      label: Text(value.label),
      selected: selected,
      onSelected: (_) {
        model.toggle(value);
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
