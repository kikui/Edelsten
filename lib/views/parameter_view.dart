import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/parameters_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

class ParameterView extends StatelessWidget {
  const ParameterView({super.key});

  @override
  Widget build(BuildContext context) {
    return BaseView<ParametersModel>(
      builder: (context, model, child) => Scaffold(
        body: LogoPage(
          children: [
            if (model.state == ViewState.busy)
              const Center(child: CircularProgressIndicator())
            else
              ButtonWidget(
                color: const Color(0xFF071938),
                text: 'Déconnexion',
                onPressed: () => _logout(context, model),
              ),
            const Text(
              'V0.1.0-beta',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFFABAFB2)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logout(BuildContext context, ParametersModel model) async {
    final disconnected = await model.logout();
    if (!context.mounted) return;
    if (disconnected) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        RoutesNames.home,
        (_) => false,
      );
    } else {
      showErrorNotification(
        context,
        title: 'Échec de la déconnexion !',
        message: 'Réessaye plus tard.',
      );
    }
  }
}
