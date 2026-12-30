import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/my_feelings_model.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Mes ressentis, mes votes, mes corrections, mes approbations et mes demandes de
/// pierres, à effacer un par un ou d'un coup.
class MyFeelingsView extends StatelessWidget {
  const MyFeelingsView({super.key});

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
      _say(
        messenger,
        failureText('Suppression impossible', isSample: model.isSample),
      );
    }
  }

  Future<void> _withdraw(
    BuildContext context,
    MyFeelingsModel model,
    Feeling feeling,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await model.remove(feeling)) {
      _say(messenger, failureText('Vote non retiré', isSample: model.isSample));
    }
  }

  Future<void> _deleteCorrection(
    BuildContext context,
    MyFeelingsModel model,
    Correction correction,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await confirmCorrectionLoss(context, correction) &&
        !await model.removeCorrection(correction)) {
      _say(
        messenger,
        failureText('Suppression impossible', isSample: model.isSample),
      );
    }
  }

  Future<void> _withdrawApproval(
    BuildContext context,
    MyFeelingsModel model,
    Correction correction,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await model.removeCorrection(correction)) {
      _say(
        messenger,
        failureText('Approbation non retirée', isSample: model.isSample),
      );
    }
  }

  Future<void> _withdrawRequest(
    BuildContext context,
    MyFeelingsModel model,
    StoneRequest request,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await model.removeRequest(request)) {
      _say(
        messenger,
        failureText('Soutien non retiré', isSample: model.isSample),
      );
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
        if (model.proposed > 0)
          'Corrections et photos proposées, à supprimer : ${model.proposed}.',
        if (model.approved > 0)
          'Approbations données, à retirer : ${model.approved}.',
        if (model.requests.isNotEmpty)
          'Pierres demandées, à retirer : ${model.requests.length}.',
        'Tu ne pourras pas les retrouver.',
      ].join('\n'),
      action: 'Tout effacer',
    );
    if (!confirmed) return;
    _say(
      messenger,
      await model.removeAll()
          ? 'Tout est effacé.'
          : failureText(
              'Tout n’a pas pu être effacé',
              isSample: model.isSample,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BaseView<MyFeelingsModel>(
      onModelReady: (model) => model.load(),
      onReturn: (model) => model.refresh(),
      builder: (context, model, child) => Scaffold(
        body: GradientBackground(
          child: Column(
            children: [
              const PageHeader(),
              const Heading(
                'Mes ressentis',
                textAlign: TextAlign.center,
                style: Heading.page,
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
      return const Loading();
    }
    return ListView(
      padding: readablePadding(context, const EdgeInsets.all(20)),
      children: [
        if (model.failed)
          RetryMessage(
            'Ressentis et corrections indisponibles.',
            online: !model.isSample,
            onRetry: model.load,
          )
        else if (model.total == 0)
          const MessageText(
            'Rien pour l’instant. Ouvre une pierre, dis ton ressenti ou vote '
            '« pareil pour moi » : tu les retrouveras ici, avec tes corrections '
            'de fiches, tes photos, tes approbations et les pierres que tu '
            'demandes.',
          )
        else ...[
          for (final (:stone, :feelings, :corrections) in model.stones) ...[
            StoneLink(stone, enabled: !model.clearing),
            for (final feeling in feelings)
              FeelingPanel(
                key: ValueKey((Feeling, feeling.id)),
                feeling: feeling,
                actions: _actions(context, model, feeling),
              ),
            for (final correction in corrections)
              CorrectionPanel(
                key: ValueKey((Correction, correction.id)),
                stone: stone,
                correction: correction,
                actions: _correctionActions(context, model, correction),
              ),
          ],
          if (model.requests.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Heading('Pierres demandées'),
            const SizedBox(height: 10),
            for (final request in model.requests)
              RequestPanel(
                key: ValueKey((StoneRequest, request.id)),
                request: request,
                stone: model.stoneOf(request),
                actions: _withdrawButton(
                  'Ne plus la demander',
                  model.isRemovingRequest(request)
                      ? null
                      : () => _withdrawRequest(context, model, request),
                ),
              ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              disabledForegroundColor: Palette.soft,
              side: const BorderSide(color: Colors.white54),
              padding: const EdgeInsets.all(14),
            ),
            icon: const Icon(Icons.delete_sweep_outlined),
            label: Text(
              model.clearing
                  ? 'Effacement… encore ${model.total}'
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
            style: const TextStyle(color: Palette.soft, fontSize: 12),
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
    return _withdrawButton(
      'Retirer mon « pareil pour moi »',
      removing ? null : () => _withdraw(context, model, feeling),
    );
  }

  Widget _correctionActions(
    BuildContext context,
    MyFeelingsModel model,
    Correction correction,
  ) {
    final removing = model.isRemovingCorrection(correction);
    if (correction.mine) {
      return MyCorrectionActions(
        correction: correction,
        onDelete: removing
            ? null
            : () => _deleteCorrection(context, model, correction),
      );
    }
    return _withdrawButton(
      'Retirer mon approbation',
      removing ? null : () => _withdrawApproval(context, model, correction),
    );
  }

  static Widget _withdrawButton(String label, VoidCallback? onPressed) =>
      TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.white10,
        ),
        icon: const Icon(Icons.close, size: 18),
        label: Text(label),
        onPressed: onPressed,
      );
}
