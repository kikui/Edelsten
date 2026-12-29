import 'package:material_ui/material_ui.dart';

class LogoWidget extends StatelessWidget {
  const LogoWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        children: [
          Image.asset('assets/images/logo.png'),
          const SizedBox(width: 20),
          const Text(
            'Edelsten',
            style: TextStyle(color: Color(0xFFB8C8E3), fontSize: 35),
          ),
        ],
      ),
    );
  }
}
