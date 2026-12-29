import 'package:edelsten/views/widgets/common/message_text.dart';
import 'package:material_ui/material_ui.dart';

/// Ce qui n'a pas pu être lu, avec de quoi réessayer.
class RetryMessage extends StatelessWidget {
  const RetryMessage(this.message, {super.key, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        MessageText(message),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          onPressed: onRetry,
          child: const Text('Réessayer'),
        ),
      ],
    );
  }
}
