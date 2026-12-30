import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/requests_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Demander une pierre absente du catalogue, et soutenir les demandes des
/// autres.
class StoneRequestsView extends StatelessWidget {
  const StoneRequestsView({super.key, this.name = ''});

  /// Ce qui a été cherché sans succès, déjà écrit dans le champ.
  final String name;

  @override
  Widget build(BuildContext context) => BaseView<RequestsModel>(
    onModelReady: (model) => model.load(),
    builder: (context, model, child) => Scaffold(
      body: GradientBackground(
        child: Column(
          children: [
            const PageHeader(),
            const Heading(
              'Pierres demandées',
              textAlign: TextAlign.center,
              style: Heading.page,
            ),
            Expanded(
              child: switch (model) {
                RequestsModel(state: ViewState.busy) => const Loading(),
                RequestsModel(failed: true) => ListView(
                  padding: readablePadding(context, const EdgeInsets.all(20)),
                  children: [
                    RetryMessage(
                      'Demandes indisponibles.',
                      online: !model.isSample,
                      onRetry: model.load,
                    ),
                  ],
                ),
                _ => _Requests(model: model, name: name),
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _Requests extends StatefulWidget {
  const _Requests({required this.model, required this.name});

  final RequestsModel model;
  final String name;

  @override
  State<_Requests> createState() => _RequestsState();
}

class _RequestsState extends State<_Requests> with DraftKeeper {
  late final TextEditingController _typed = TextEditingController(
    text: widget.name.length > StoneRequest.maxNameLength ? '' : widget.name,
  );
  bool _sending = false;

  /// Ce que la dernière demande a donné, tant qu'on n'a rien retapé.
  String? _result;

  RequestsModel get _model => widget.model;

  @override
  String get draftId => 'request';

  @override
  Map<String, dynamic> get draft => {'name': _typed.text};

  /// L'emporte sur un nom venu de la recherche : lui n'est écrit nulle part
  /// ailleurs.
  @override
  void fill(Map<String, dynamic> draft) =>
      _typed.text = draft['name'] as String;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));

  static const String _gone =
      'Cette demande est masquée : elle a été signalée.';

  Future<void> _ask() async {
    final name = StoneRequest.clean(_typed.text);
    // Sur un téléphone, le clavier reviendrait cacher les demandes.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _sending = true;
      _result = null;
    });
    final outcome = await _model.ask(name);
    if (outcome == RequestOutcome.done) {
      await dropDraft();
    } else if (outcome == RequestOutcome.failed && !_model.isSample) {
      await keepDraft();
    }
    if (!mounted) return;
    setState(() {
      _sending = false;
      _result = switch (outcome) {
        RequestOutcome.done => '« $name » est demandée, merci.',
        RequestOutcome.hidden => _gone,
        RequestOutcome.failed => failureText(
          'Demande impossible',
          isSample: _model.isSample,
        ),
      };
      if (outcome == RequestOutcome.done) _typed.clear();
    });
  }

  Future<void> _toggle(StoneRequest request) async {
    final outcome = await _model.toggle(request);
    if (!mounted || outcome == RequestOutcome.done) return;
    _say(
      outcome == RequestOutcome.hidden
          ? _gone
          : failureText(
              request.supported
                  ? 'Soutien non retiré'
                  : 'Soutien non enregistré',
              isSample: _model.isSample,
            ),
    );
  }

  Future<void> _report(StoneRequest request) async {
    final confirmed = await confirmLoss(
      context,
      title: 'Signaler cette demande ?',
      content:
          'Insulte, publicité, pas une pierre… Tu ne la verras plus. Signalée '
          'par ${Feeling.maxReports} personnes, elle est masquée pour tout le '
          'monde.',
      action: 'Signaler',
      keep: 'Annuler',
    );
    if (!confirmed) return;
    final outcome = await _model.report(request);
    if (!mounted) return;
    _say(
      outcome == RequestOutcome.failed
          ? failureText('Signalement impossible', isSample: _model.isSample)
          : 'Demande signalée, merci.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final requests = _model.requests;
    return ListView(
      padding: readablePadding(context, const EdgeInsets.all(20)),
      children: [
        Text(
          [
            if (_model.isSample)
              'Communauté d’exemple : demandes et soutiens inventés.',
            'Une pierre manque au grimoire ? Demande-la, ou soutiens celles '
                'des autres : les plus soutenues sont en tête.',
          ].join('\n'),
          style: const TextStyle(color: Palette.soft),
        ),
        const SizedBox(height: 16),
        _form(context),
        const SizedBox(height: 24),
        if (requests.isEmpty)
          const MessageText('Aucune demande pour l’instant. Fais la première !')
        else ...[
          const Heading('Les plus soutenues'),
          const SizedBox(height: 10),
          for (final request in requests)
            RequestPanel(
              key: ValueKey(request.id),
              request: request,
              stone: _model.stoneNamed(request.name),
              actions: _actions(context, request),
            ),
        ],
        Text(
          _model.isSample
              ? 'Pour l’instant, tes demandes restent sur cet appareil.'
              : 'Le nom de la pierre et le nombre de personnes sont visibles '
                    'par tout le monde, jamais qui la demande.',
          textAlign: TextAlign.center,
          style: CommunityPanel.small,
        ),
      ],
    );
  }

  Widget _form(BuildContext context) {
    final name = StoneRequest.clean(_typed.text);
    final problem = StoneRequest.problemOf(name);
    final stone = _model.stoneNamed(name);
    final request = _model.requestNamed(name);
    final short = name.length < StoneRequest.minNameLength;
    final blocked = _model.full && request?.supported != true;
    final hint = problem != null
        ? null
        : stone != null
        ? '« ${stone.title} » est déjà dans le grimoire.'
        : request != null && request.supported
        ? 'Tu la demandes déjà.'
        : blocked
        ? '${StoneRequest.maxSupported} pierres au plus par personne : retire '
              'un soutien pour en demander une autre.'
        : request != null
        ? 'Déjà demandée par ${request.supports} '
              'personne${request.supports > 1 ? 's' : ''} : ton soutien s’y '
              'ajoute.'
        : null;
    final ready =
        problem == null &&
        !short &&
        stone == null &&
        !blocked &&
        request?.supported != true &&
        !_sending;
    final message = _result ?? hint;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            draftNotice,
            TextField(
              controller: _typed,
              maxLength: StoneRequest.maxNameLength,
              autocorrect: false,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _result = null),
              onSubmitted: (_) {
                if (ready) _ask();
              },
              decoration: InputDecoration(
                label: FittingLabel('Nom de la pierre'),
                errorText: problem,
                errorMaxLines: 6,
                border: const OutlineInputBorder(),
              ),
            ),
            // Un bloc à part : un lecteur d'écran l'annonce, au lieu de le lire
            // avec le nom du champ.
            if (message != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(message),
                ),
              ),
            if (stone != null)
              TextButton(
                onPressed: () =>
                    Navigator.pushNamed(context, RoutesNames.stone(stone.id)),
                child: Text('Lire la fiche ${stone.title}'),
              ),
            const SizedBox(height: 4),
            FilledButton(
              style: FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
              onPressed: ready ? _ask : null,
              child: Text(
                _sending
                    ? 'Envoi…'
                    : request == null || request.supported
                    ? 'Demander cette pierre'
                    : 'Soutenir cette demande',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actions(BuildContext context, StoneRequest request) {
    final colors = Theme.of(context).colorScheme;
    final supported = request.supported;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              toggled: supported,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: supported
                      ? colors.onSecondary
                      : Colors.white,
                  disabledForegroundColor: Palette.soft,
                  backgroundColor: supported
                      ? colors.secondary
                      : Colors.white10,
                ),
                icon: Icon(supported ? Icons.check : Icons.add, size: 18),
                label: Text('Je la veux aussi (${request.supports})'),
                onPressed: _model.full && !supported
                    ? null
                    : () => _toggle(request),
              ),
            ),
          ),
        ),
        if (!supported)
          IconButton(
            tooltip: 'Signaler cette demande : ${request.name}',
            color: Palette.soft,
            icon: const Icon(Icons.flag_outlined),
            onPressed: () => _report(request),
          ),
      ],
    );
  }
}
