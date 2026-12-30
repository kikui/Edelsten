import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/backup_model.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Sauver mes notes et mes favoris dans un fichier, et les reprendre ailleurs.
class BackupView extends StatelessWidget {
  const BackupView({super.key});

  static const double _maxWidth = 480;

  @override
  Widget build(BuildContext context) => BaseView<BackupModel>(
    onModelReady: (model) => model.load(),
    builder: (context, model, child) => Scaffold(
      body: GradientBackground(
        child: Column(
          children: [
            const PageHeader(),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Sauver mes notes et favoris',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 20),
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxWidth),
                  child: _content(model),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _content(BackupModel model) {
    if (model.state == ViewState.busy) {
      return const Center(child: CircularProgressIndicator());
    }
    final message = model.message;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (message != null)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white12,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white54),
            ),
            child: Semantics(
              liveRegion: true,
              child: Text(message, style: const TextStyle(color: Colors.white)),
            ),
          ),
        if (model.failed)
          RetryMessage('Notes ou favoris illisibles.', onRetry: model.load)
        else ...[
          _paragraph(
            model.current.isEmpty
                ? 'Rien à sauver sur cet appareil pour l’instant.'
                : 'Sur cet appareil : ${model.contents}. Le fichier se range où '
                      'tu veux ; l’appli ne l’envoie nulle part.',
          ),
          // Son propre contexte : le menu d'un iPad part du bouton.
          Builder(
            builder: (context) => _button(
              Icons.save_alt,
              'Sauver dans un fichier',
              model.current.isEmpty
                  ? null
                  : () {
                      final box = context.findRenderObject()! as RenderBox;
                      model.save(
                        origin: box.localToGlobal(Offset.zero) & box.size,
                      );
                    },
            ),
          ),
          _paragraph(
            'Sur l’autre appareil, ouvre cette page et choisis ce fichier. Ce '
            'qui manque s’ajoute ; rien de ce qui y est déjà n’est remplacé ni '
            'supprimé.',
          ),
          _button(Icons.file_open, 'Reprendre un fichier', model.restore),
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Text(
              'Le fichier n’est pas protégé : qui l’ouvre peut lire tes notes. '
              'Il ne contient ni ton pseudo, ni tes ressentis, ni tes votes.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
        ],
      ],
    );
  }

  static Widget _paragraph(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(text, style: const TextStyle(color: Colors.white, height: 1.4)),
  );

  static Widget _button(IconData icon, String label, VoidCallback? onPressed) =>
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white70,
          side: const BorderSide(color: Colors.white54),
          padding: const EdgeInsets.all(14),
        ),
        icon: Icon(icon),
        label: Text(label),
        onPressed: onPressed,
      );
}
