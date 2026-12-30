import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/locator.dart';
import 'package:edelsten/views/widgets/common/message_text.dart';
import 'package:material_ui/material_ui.dart';

/// Ce qui n'a pas pu être lu, avec de quoi réessayer.
class RetryMessage extends StatefulWidget {
  const RetryMessage(
    this.message, {
    super.key,
    required this.onRetry,
    this.online = false,
    this.reassuring = true,
  });

  /// Une phrase, avec son point.
  final String message;
  final VoidCallback onRetry;

  /// Vrai si cela se lit en ligne : le message parle alors du réseau, et tout
  /// se relit seul quand il revient.
  final bool online;

  /// Rappeler ce qui marche sans réseau. Une fois par écran suffit.
  final bool reassuring;

  @override
  State<RetryMessage> createState() => _RetryMessageState();
}

class _RetryMessageState extends State<RetryMessage> {
  final NetworkStatus _network = locator<NetworkStatus>();

  @override
  void initState() {
    super.initState();
    _network.addListener(_changed);
  }

  @override
  void dispose() {
    _network.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!widget.online) return;
    setState(() {});
    if (!_network.offline) widget.onRetry();
  }

  String get _message {
    final message = widget.message;
    if (!widget.online) return message;
    if (!_network.offline) return '$message Vérifie ta connexion.';
    return [
      '${message.substring(0, message.length - 1)} : tu es hors connexion.',
      if (widget.reassuring)
        'Les fiches, tes favoris et tes notes s’ouvrent sans réseau.',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        MessageText(_message),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          onPressed: widget.onRetry,
          child: const Text('Réessayer'),
        ),
      ],
    );
  }
}
