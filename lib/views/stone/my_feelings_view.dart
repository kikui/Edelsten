import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/my_feelings_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Tous les ressentis que j'ai écrits et votés, à effacer un par un ou d'un
/// coup.
class MyFeelingsView extends StatelessWidget {
  const MyFeelingsView({super.key});

  Future<void> _openStone(
    BuildContext context,
    MyFeelingsModel model,
    Stone stone,
  ) async {
    await Navigator.pushNamed(context, RoutesNames.stone, arguments: stone);
    await model.refresh();
  }

  static void _say(ScaffoldMessengerState messenger, String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));

  Future<void> _delete(
    BuildContext context,
    MyFeelingsModel model,
    Feeling feeling,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmLoss(
      context,
      title: 'Supprimer ton ressenti ?',
      content: 'Il disparaîtra de la fiche.',
      action: 'Supprimer',
    );
    if (confirmed && !await model.remove(feeling)) {
      _say(messenger, 'Suppression impossible, réessaye.');
    }
  }

  Future<void> _withdraw(
    BuildContext context,
    MyFeelingsModel model,
    Feeling feeling,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await model.remove(feeling)) {
      _say(messenger, 'Vote non retiré, réessaye.');
    }
  }

  Future<void> _removeAll(BuildContext context, MyFeelingsModel model) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmLoss(
      context,
      title: 'Tout effacer ?',
      content: [
        if (model.written > 0)
          'Ressentis écrits, à supprimer : ${model.written}.',
        if (model.voted > 0)
          '« Pareil pour moi » donnés, à retirer : ${model.voted}.',
        'Tu ne pourras pas les retrouver.',
      ].join('\n'),
      action: 'Tout effacer',
    );
    if (!confirmed) return;
    _say(
      messenger,
      await model.removeAll()
          ? 'Tout est effacé.'
          : 'Tout n’a pas pu être effacé, réessaye.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return BaseView<MyFeelingsModel>(
      onModelReady: (model) => model.load(),
      builder: (context, model, child) => Scaffold(
        body: GradientBackground(
          child: Column(
            children: [
              const PageHeader(),
              const Text(
                'Mes ressentis',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 20),
              ),
              Expanded(child: _content(context, model)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, MyFeelingsModel model) {
    if (model.state == ViewState.busy) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (model.failed)
          RetryMessage('Ressentis indisponibles.', onRetry: model.load)
        else if (model.stones.isEmpty)
          const MessageText(
            'Rien pour l’instant. Ouvre une pierre, dis ton ressenti ou vote '
            '« pareil pour moi » : tu les retrouveras ici.',
          )
        else ...[
          for (final (:stone, :feelings) in model.stones) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.chevron_right),
                label: Text(
                  stone.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onPressed: model.clearing
                    ? null
                    : () => _openStone(context, model, stone),
              ),
            ),
            for (final feeling in feelings)
              FeelingPanel(
                key: ValueKey(feeling.id),
                feeling: feeling,
                actions: _actions(context, model, feeling),
              ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white70,
              side: const BorderSide(color: Colors.white54),
              padding: const EdgeInsets.all(14),
            ),
            icon: const Icon(Icons.delete_sweep_outlined),
            label: Text(
              model.clearing
                  ? 'Effacement… encore ${model.written + model.voted}'
                  : 'Tout effacer',
            ),
            onPressed: model.clearing ? null : () => _removeAll(context, model),
          ),
          const SizedBox(height: 16),
          Text(
            model.isSample
                ? 'Gardés sur cet appareil : effacer les données de l’appli les '
                      'efface aussi.'
                : 'Seul cet appareil peut les effacer. Avant de vider les '
                      'données de l’appli, efface-les ici : sinon ils resteront '
                      'en ligne.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 8),
          CommunityNotice(isSample: model.isSample),
        ],
      ],
    );
  }

  Widget _actions(
    BuildContext context,
    MyFeelingsModel model,
    Feeling feeling,
  ) {
    final removing = model.isRemoving(feeling);
    if (feeling.mine) {
      return MyFeelingActions(
        feeling: feeling,
        onDelete: removing ? null : () => _delete(context, model, feeling),
      );
    }
    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.white10,
      ),
      icon: const Icon(Icons.close, size: 18),
      label: const Text('Retirer mon « pareil pour moi »'),
      onPressed: removing ? null : () => _withdraw(context, model, feeling),
    );
  }
}
