import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/register_model.dart';
import 'package:edelsten/routes/routes_names.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

class RegisterView extends StatelessWidget {
  const RegisterView({super.key});

  @override
  Widget build(BuildContext context) {
    return BaseView<RegisterModel>(
      builder: (context, model, child) => Scaffold(
        body: LogoPage(
          children: [
            InputFieldWidget(
              fieldText: 'Email',
              fieldController: model.emailController,
              keyboardType: TextInputType.emailAddress,
            ),
            InputFieldWidget(
              fieldText: 'Pseudo',
              fieldController: model.usernameController,
            ),
            InputFieldWidget(
              fieldText: 'Mot de passe',
              fieldController: model.passwordController,
              obscureText: true,
            ),
            InputFieldWidget(
              fieldText: 'Confirmation du mot de passe',
              fieldController: model.passwordCheckerController,
              obscureText: true,
            ),
            if (model.state == ViewState.busy)
              const Center(child: CircularProgressIndicator())
            else
              ButtonWidget(
                color: const Color(0xFF071938),
                text: "S'inscrire",
                onPressed: () => _register(context, model),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _register(BuildContext context, RegisterModel model) async {
    final success = await model.register();
    if (!context.mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).clearSnackBars();
      Navigator.pushReplacementNamed(context, RoutesNames.stones);
    } else {
      showErrorNotification(
        context,
        title: 'Inscription échouée',
        message: model.errorMessage,
      );
    }
  }
}
