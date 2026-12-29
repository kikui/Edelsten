import 'package:edelsten/views/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

class InComingView extends StatelessWidget {
  const InComingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: GradientBackground(
        child: Center(child: MessageText('Encore un peu de patience...')),
      ),
    );
  }
}
