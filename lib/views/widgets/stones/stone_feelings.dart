import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/feeling_list_model.dart';
import 'package:edelsten/core/viewmodels/feelings_model.dart';
import 'package:edelsten/views/stone/feeling_form_view.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:edelsten/views/widgets/stones/feeling_panel.dart';
import 'package:edelsten/views/widgets/stones/stone_trend_card.dart';
import 'package:material_ui/material_ui.dart';

/// Ce que la communauté ressent avec une pierre. Toucher une tendance ne laisse
/// que les ressentis qui en parlent.
class FeelingsStoneWidget extends StatefulWidget {
  const FeelingsStoneWidget({
    super.key,
    required this.stoneId,
    required this.stoneTitle,
    required this.model,
    required this.onOpenStone,
  });

  final String stoneId;
  final String stoneTitle;
  final FeelingsModel model;

  /// Ouvre la fiche d'une pierre au ressenti proche.
  final void Function(String stoneId) onOpenStone;

  @override
  State<FeelingsStoneWidget> createState() => _FeelingsStoneWidgetState();
}

class _FeelingsStoneWidgetState extends State<FeelingsStoneWidget> {
  /// Ce qui répond au choix : combien de ressentis en parlent, et le premier.
  final GlobalKey _answer = GlobalKey();

  /// Un par tendance, mot ou chakra : de quoi y revenir au clavier.
  final Map<Enum, FocusNode> _trendNodes = {};
  final FocusNode _showAllNode = FocusNode();
  final FocusNode _moreNode = FocusNode();

  FeelingsModel get _model => widget.model;

  @override
  void dispose() {
    _showAllNode.dispose();
    _moreNode.dispose();
    for (final node in _trendNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _write() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) =>
            FeelingFormView(stoneTitle: widget.stoneTitle, model: _model),
      ),
    );
  }

  /// Sur un téléphone, les ressentis sont sous les tendances : sans défiler,
  /// en toucher une semblerait ne rien faire.
  void _showAnswer() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final answer = _answer.currentContext;
      if (answer == null || !_model.isFiltered) return;
      final fits =
          answer.size!.height <=
          Scrollable.of(answer).position.viewportDimension;
      Scrollable.ensureVisible(
        answer,
        duration: const Duration(milliseconds: 300),
        // Trop haute pour l'écran, son début. Sinon, rien ne bouge si elle se
        // voit déjà.
        alignmentPolicy: fits
            ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
            : ScrollPositionAlignmentPolicy.explicit,
      );
    });
  }

  void _showAll() {
    // Le bouton s'en va : au clavier, on repart de la tendance touchée plutôt
    // que du haut de la fiche.
    if (_showAllNode.hasFocus) {
      _trendNodes[_model.word ?? _model.chakra]?.requestFocus();
    }
    _model.showAll();
  }

  Future<void> _readMore() async {
    final messenger = ScaffoldMessenger.of(context);
    final read = await _model.readMore();
    if (!mounted) return;
    if (!read) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            failureText(
              'Impossible de lire les autres',
              isSample: _model.isSample,
            ),
          ),
        ),
      );
    } else if (_moreNode.hasFocus) {
      // Les nouveaux prennent la place du bouton, qui descend ou s'en va : au
      // clavier, on repart juste avant eux.
      _moreNode.previousFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_model.state == ViewState.busy) {
      return const Loading();
    }
    if (_model.failed) {
      return SingleChildScrollView(
        child: RetryMessage(
          'Ressentis indisponibles.',
          online: !_model.isSample,
          onRetry: () => _model.load(widget.stoneId),
        ),
      );
    }
    final cards = [
      for (final feeling in _model.shown)
        FeelingCard(key: ValueKey(feeling.id), feeling: feeling, model: _model),
    ];
    // Un vote change les tendances au-dessus de lui, parfois des secondes après :
    // sans SteadySliver, la carte votée partirait sous l'écran d'un téléphone.
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          sliver: SteadySliver(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _trends(),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverToBoxAdapter(child: _start(context, cards)),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          sliver: SliverList.list(children: _rest(cards)),
        ),
      ],
    );
  }

  /// D'un seul tenant : la réponse existe dès qu'on touche une tendance, même
  /// loin sous l'écran.
  Widget _start(BuildContext context, List<Widget> cards) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!_model.hasMine)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.secondary,
              foregroundColor: Theme.of(context).colorScheme.onSecondary,
              padding: const EdgeInsets.all(14),
            ),
            icon: const Icon(Icons.edit),
            label: const Text('Dire mon ressenti'),
            onPressed: _write,
          ),
        ),
      CommunityNotice(isSample: _model.isSample),
      const SizedBox(height: 12),
      Column(
        key: _answer,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_model.isFiltered)
            ..._filter(cards.length)
          else if (cards.isEmpty)
            const MessageText('Personne n’a encore dit son ressenti.'),
          // La réponse dit d'appuyer dessus : il vient à l'écran avec elle, même
          // sur un téléphone couché.
          if (cards.isEmpty && _model.mayHaveMore) _more(),
          ?cards.firstOrNull,
        ],
      ),
    ],
  );

  List<Widget> _rest(List<Widget> cards) => [
    ...cards.skip(1),
    // Sans aucune carte, il est déjà juste sous la réponse.
    if (_model.mayHaveMore && cards.isNotEmpty)
      _more()
    else if (!_model.mayHaveMore && _model.hasReadMore)
      Padding(
        key: const ValueKey('end'),
        padding: const EdgeInsets.all(14),
        child: Semantics(
          liveRegion: true,
          child: const Text(
            'Il n’y en a pas d’autres.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Palette.soft),
          ),
        ),
      ),
    // En dernier : un vote peut les changer, sans rien déplacer au-dessus.
    if (_model.close.isNotEmpty) ...[
      const SizedBox(height: 12),
      const Heading('Pierres au ressenti proche'),
      const SizedBox(height: 8),
      for (final close in _model.close)
        CloseStoneCard(
          key: ValueKey('close-${close.stone.id}'),
          close: close,
          onTap: () => widget.onOpenStone(close.stone.id),
        ),
    ],
  ];

  Widget _more() => TextButton(
    key: const ValueKey('more'),
    focusNode: _moreNode,
    style: TextButton.styleFrom(
      foregroundColor: Colors.white,
      padding: const EdgeInsets.all(14),
    ),
    // Pas désactivé pendant la lecture : il perdrait le clavier.
    onPressed: _readMore,
    child: Text(_model.readingMore ? 'Lecture…' : 'En voir d’autres'),
  );

  List<Widget> _trends() {
    final trends = _model.trends;
    if (trends == null) return const [];
    final words = trends.shared.take(StoneTrends.shown).toList();
    final chakras = trends.sharedChakras.take(StoneTrends.shown).toList();
    return [
      if (words.isNotEmpty) ...[
        const Heading('Les plus partagés'),
        const SizedBox(height: 2),
        const Text(
          'Touche une tendance pour lire ceux qui en parlent.',
          style: TextStyle(color: Palette.soft, fontSize: 13),
        ),
        const SizedBox(height: 8),
        for (final trend in words)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _button(
              trend.word,
              selected: _model.word == trend.word,
              choose: () => _model.toggle(trend.word),
              child: TrendBar(trend: trend, total: trends.people),
            ),
          ),
        const SizedBox(height: 8),
      ],
      // Sans « sur 20 » : les autres n'ont pas dit non, c'est facultatif.
      if (chakras.isNotEmpty) ...[
        const Heading('Chakras les plus cités'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (:chakra, :people) in chakras)
              _button(
                chakra,
                selected: _model.chakra == chakra,
                choose: () => _model.toggleChakra(chakra),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '${chakra.label} ($people personnes)',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    ];
  }

  Widget _button(
    Enum name, {
    required bool selected,
    required VoidCallback choose,
    required Widget child,
  }) => _TrendButton(
    focusNode: _trendNodes.putIfAbsent(name, FocusNode.new),
    selected: selected,
    onTap: () {
      choose();
      _showAnswer();
    },
    child: child,
  );

  /// Combien de ressentis parlent de ce qu'on a touché, et de quoi tous les
  /// revoir. « Sur 28 » : les tendances comptent des personnes, pas des textes.
  List<Widget> _filter(int count) {
    final about = switch (_model.word) {
      final word? => 'de « ${word.label} »',
      null => 'du chakra « ${_model.chakra!.label} »',
    };
    return [
      Semantics(
        liveRegion: true,
        child: Heading(
          count == 0
              ? 'Aucun ressenti montré ici ne parle $about.'
              : '$count ${count > 1 ? 'ressentis' : 'ressenti'} sur '
                    '${_model.feelings.length} '
                    '${count > 1 ? 'parlent' : 'parle'} $about',
        ),
      ),
      if (count == 0) ...[
        const SizedBox(height: 4),
        Text(
          _model.mayHaveMore
              ? 'La fiche ne montre pas encore tous les ressentis : appuie sur '
                    '« En voir d’autres ».'
              : 'La tendance compte aussi des ressentis que la fiche ne montre '
                    'pas.',
          style: const TextStyle(color: Palette.soft, fontSize: 13),
        ),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          icon: const Icon(Icons.close, size: 18),
          label: const Text('Tout montrer'),
          focusNode: _showAllNode,
          onPressed: _showAll,
        ),
      ),
      const SizedBox(height: 4),
    ];
  }
}

/// Une tendance à toucher, entourée une fois choisie.
class _TrendButton extends StatelessWidget {
  const _TrendButton({
    required this.focusNode,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final FocusNode focusNode;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white10,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: selected
          ? const BorderSide(color: Colors.white, width: 2)
          : BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    // Dite d'un bloc : le nom, le compte, et si elle est choisie.
    child: MergeSemantics(
      child: Semantics(
        button: true,
        toggled: selected,
        child: InkWell(
          focusNode: focusNode,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class FeelingCard extends StatelessWidget {
  const FeelingCard({super.key, required this.feeling, required this.model});

  final Feeling feeling;
  final FeelingListModel model;

  Future<void> _vote(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await model.toggleVote(feeling)) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            model.has(feeling)
                ? failureText('Vote non enregistré', isSample: model.isSample)
                : 'Ce ressenti vient d’être supprimé ou masqué.',
          ),
        ),
      );
    }
  }

  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmLoss(
      context,
      title: 'Supprimer ton ressenti ?',
      content: 'Il disparaîtra de la fiche.',
      action: 'Supprimer',
    );
    if (confirmed && !await model.delete(feeling)) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            failureText('Suppression impossible', isSample: model.isSample),
          ),
        ),
      );
    }
  }

  Future<void> _report(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmLoss(
      context,
      title: 'Signaler ce ressenti ?',
      content:
          'Insulte, publicité, coordonnées de quelqu’un… Tu ne le verras plus. '
          'Signalé par ${Feeling.maxReports} personnes, il est masqué pour '
          'tout le monde.',
      action: 'Signaler',
      keep: 'Annuler',
    );
    if (!confirmed) return;
    final reported = await model.report(feeling);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          reported
              ? 'Ressenti signalé, merci.'
              : failureText('Signalement impossible', isSample: model.isSample),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FeelingPanel(
    feeling: feeling,
    actions: feeling.mine
        ? MyFeelingActions(feeling: feeling, onDelete: () => _delete(context))
        : _othersActions(context),
  );

  Widget _othersActions(BuildContext context) => Row(
    children: [
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: _voteButton(context),
        ),
      ),
      IconButton(
        tooltip: 'Signaler ce ressenti',
        color: Palette.soft,
        icon: const Icon(Icons.flag_outlined),
        onPressed: () => _report(context),
      ),
    ],
  );

  Widget _voteButton(BuildContext context) {
    final voted = feeling.voted;
    return Semantics(
      toggled: voted,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: voted
              ? Theme.of(context).colorScheme.onSecondary
              : Colors.white,
          backgroundColor: voted
              ? Theme.of(context).colorScheme.secondary
              : Colors.white10,
        ),
        icon: Icon(voted ? Icons.check : Icons.add, size: 18),
        label: Text('Pareil pour moi (${feeling.votes})'),
        onPressed: () => _vote(context),
      ),
    );
  }
}
