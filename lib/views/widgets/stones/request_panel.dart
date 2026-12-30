import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:material_ui/material_ui.dart';

/// Une pierre demandée, avec [actions] en dessous. Commun à la page des demandes
/// et à « Mes ressentis ».
class RequestPanel extends StatelessWidget {
  const RequestPanel({
    super.key,
    required this.request,
    required this.actions,
    this.stone,
  });

  final StoneRequest request;
  final Widget actions;

  /// Si elle est entrée au catalogue depuis.
  final Stone? stone;

  String get _status {
    if (request.hidden) {
      return 'Masquée après ${Feeling.maxReports} signalements : seuls ceux '
          'qui la demandent la voient.';
    }
    return switch (request.supports) {
      1 => 'Demandée par ${request.supported ? 'toi seulement' : '1 personne'}',
      final supports => 'Demandée par $supports personnes',
    };
  }

  @override
  Widget build(BuildContext context) {
    final stone = this.stone;
    return CommunityPanel(
      mine: request.supported,
      children: [
        Text(
          request.name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        if (stone == null)
          Text(_status, style: CommunityPanel.small)
        else ...[
          const Text(
            'Elle est entrée dans le grimoire.',
            style: CommunityPanel.small,
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () =>
                Navigator.pushNamed(context, RoutesNames.stone(stone.id)),
            child: Text('Lire la fiche ${stone.title}'),
          ),
        ],
        const SizedBox(height: 4),
        actions,
      ],
    );
  }
}
