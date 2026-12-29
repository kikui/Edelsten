import 'package:edelsten/core/french_date.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/feelings_model.dart';
import 'package:edelsten/views/stone/feeling_form_view.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:material_ui/material_ui.dart';

/// Ce que la communauté ressent avec une pierre.
class FeelingsStoneWidget extends StatelessWidget {
  const FeelingsStoneWidget({
    super.key,
    required this.stoneId,
    required this.stoneTitle,
    required this.model,
  });

  final String stoneId;
  final String stoneTitle;
  final FeelingsModel model;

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
      return const Center(child: CircularProgressIndicator());
    }
    if (model.failed) {
      return SingleChildScrollView(
        child: RetryMessage(
          'Ressentis indisponibles.',
          onRetry: () => model.load(stoneId),
        ),
      );
    }
    final trends = model.trends;
    final shared = trends?.shared.take(_shownTrends).toList() ?? const [];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (trends != null && shared.isNotEmpty) ...[
          const Text(
            'Les plus partagés',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          for (final trend in shared)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TrendBar(trend: trend, total: trends.people),
            ),
          const SizedBox(height: 6),
        ],
        if (!model.hasMine)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.secondary,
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
      ],
    );
  }
}

class FeelingCard extends StatelessWidget {
  const FeelingCard({super.key, required this.feeling, required this.model});

  final Feeling feeling;
  final FeelingsModel model;

  Future<void> _vote(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await model.toggleVote(feeling)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Vote non enregistré, réessaye.')),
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
        const SnackBar(content: Text('Suppression impossible, réessaye.')),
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
              : 'Signalement impossible, réessaye.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white12,
        borderRadius: BorderRadius.circular(16),
        border: feeling.mine ? Border.all(color: Colors.white54) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${feeling.author}${feeling.mine ? ' (toi)' : ''}, '
            'le ${frenchDate(feeling.date)}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final word in feeling.words) _word(word.label)],
          ),
          if (feeling.text.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(feeling.text, style: const TextStyle(color: Colors.white)),
          ],
          if (feeling.hidden) ...[
            const SizedBox(height: 8),
            const Text(
              'Masqué après ${Feeling.maxReports} signalements : personne '
              'd’autre ne le voit. Tu peux le supprimer et en écrire un autre.',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
          const SizedBox(height: 4),
          feeling.mine ? _mineActions(context) : _othersActions(context),
        ],
      ),
    );
  }

  Widget _word(String label) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF182132),
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
      ),
    ),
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
        color: Colors.white70,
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
          foregroundColor: Colors.white,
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

  Widget _mineActions(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(switch (feeling.votes) {
          0 => 'Pas encore de « pareil pour moi »',
          1 => 'Pareil pour 1 personne',
          final votes => 'Pareil pour $votes personnes',
        }, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ),
      IconButton(
        tooltip: 'Supprimer mon ressenti',
        color: Colors.white,
        icon: const Icon(Icons.delete_outline),
        onPressed: () => _delete(context),
      ),
    ],
  );
}
