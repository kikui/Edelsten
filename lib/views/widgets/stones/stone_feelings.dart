import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/feeling_list_model.dart';
import 'package:edelsten/core/viewmodels/feelings_model.dart';
import 'package:edelsten/views/stone/feeling_form_view.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:edelsten/views/widgets/stones/feeling_panel.dart';
import 'package:edelsten/views/widgets/stones/stone_trend_card.dart';
import 'package:material_ui/material_ui.dart';

/// Ce que la communauté ressent avec une pierre.
class FeelingsStoneWidget extends StatelessWidget {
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

  static const int _shownTrends = 3;

  void _write(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => FeelingFormView(stoneTitle: stoneTitle, model: model),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (model.state == ViewState.busy) {
      return const Loading();
    }
    if (model.failed) {
      return SingleChildScrollView(
        child: RetryMessage(
          'Ressentis indisponibles.',
          online: !model.isSample,
          onRetry: () => model.load(stoneId),
        ),
      );
    }
    final trends = model.trends;
    final shared = trends?.shared.take(_shownTrends).toList() ?? const [];
    final chakras = trends?.sharedChakras.take(_shownTrends).toList() ?? [];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (trends != null && shared.isNotEmpty) ...[
          const Heading('Les plus partagés'),
          const SizedBox(height: 8),
          for (final trend in shared)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TrendBar(trend: trend, total: trends.people),
            ),
          const SizedBox(height: 6),
        ],
        // Sans « sur 20 » : les autres n'ont pas dit non, c'est facultatif.
        if (chakras.isNotEmpty) ...[
          const Heading('Chakras les plus cités'),
          const SizedBox(height: 4),
          Text(
            [
              for (final (:chakra, :people) in chakras)
                '${chakra.label} ($people personnes)',
            ].join(', '),
            style: const TextStyle(color: Colors.white),
          ),
          const SizedBox(height: 16),
        ],
        if (!model.hasMine)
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
              onPressed: () => _write(context),
            ),
          ),
        CommunityNotice(isSample: model.isSample),
        const SizedBox(height: 12),
        if (model.feelings.isEmpty)
          const MessageText('Personne n’a encore dit son ressenti.'),
        for (final feeling in model.feelings)
          FeelingCard(
            key: ValueKey(feeling.id),
            feeling: feeling,
            model: model,
          ),
        // En dernier : un vote peut les changer, sans rien déplacer au-dessus.
        if (model.close.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Heading('Pierres au ressenti proche'),
          const SizedBox(height: 8),
          for (final close in model.close)
            CloseStoneCard(
              key: ValueKey('close-${close.stone.id}'),
              close: close,
              onTap: () => onOpenStone(close.stone.id),
            ),
        ],
      ],
    );
  }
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
