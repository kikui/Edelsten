import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

class LogoWidget extends StatelessWidget {
  const LogoWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        children: [
          // Dans un navigateur, l'écran d'ouverture (`web/index.html`) l'a déjà
          // téléchargé : la même adresse évite de le payer deux fois.
          kIsWeb
              ? Image.network('logo.png')
              : Image.asset('assets/images/logo.png'),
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
