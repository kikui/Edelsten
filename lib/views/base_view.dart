import 'package:edelsten/locator.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Crée le modèle d'un écran, le donne à [builder] à chaque changement, et le
/// ferme avec l'écran.
class BaseView<T extends ChangeNotifier> extends StatelessWidget {
  const BaseView({super.key, required this.builder, this.onModelReady});

  final Widget Function(BuildContext context, T model, Widget? child) builder;
  final void Function(T model)? onModelReady;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<T>(
      create: (_) {
        final model = locator<T>();
        onModelReady?.call(model);
        return model;
      },
      child: Consumer<T>(builder: builder),
    );
  }
}
