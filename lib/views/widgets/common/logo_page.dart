import 'package:edelsten/views/widgets/common/gradient_background.dart';
import 'package:edelsten/views/widgets/common/logo.dart';
import 'package:material_ui/material_ui.dart';

/// Le logo, puis [children] en colonne : accueil, connexion, paramètres.
class LogoPage extends StatelessWidget {
  const LogoPage({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LogoWidget(),
                  const SizedBox(height: 80),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
