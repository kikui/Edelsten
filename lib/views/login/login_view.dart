import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/login_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

class LoginView extends StatelessWidget {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    return BaseView<LoginModel>(
      builder: (context, model, child) => Scaffold(
        body: LogoPage(
          children: [
            InputFieldWidget(
              fieldText: 'Email',
              fieldController: model.emailController,
              keyboardType: TextInputType.emailAddress,
            ),
            InputFieldWidget(
              fieldText: 'Mot de passe',
              fieldController: model.passwordController,
              obscureText: true,
            ),
            if (model.state == ViewState.busy)
              const Center(child: CircularProgressIndicator())
            else
              ButtonWidget(
                color: const Color(0xFF071938),
                text: 'Se connecter',
                onPressed: () => _login(context, model),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _login(BuildContext context, LoginModel model) async {
    final success = await model.login();
    if (!context.mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).clearSnackBars();
      Navigator.pushReplacementNamed(context, RoutesNames.stones);
    } else {
      showErrorNotification(
        context,
        title: 'Connexion échouée',
        message: model.errorMessage,
      );
    }
  }
}
