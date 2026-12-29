import 'package:edelsten/core/models/quote.dart';
import 'package:edelsten/views/widgets/common/link_line.dart';
import 'package:material_ui/material_ui.dart';

/// La phrase du jour ; son auteur et son œuvre ouvrent la page dont elle vient.
class QuoteOfDay extends StatefulWidget {
  const QuoteOfDay({super.key, required this.quote, required this.onResume});

  /// Null : rien à montrer.
  final Quote? quote;

  /// L'appli revient au premier plan, peut-être un autre jour.
  final VoidCallback onResume;

  @override
  State<QuoteOfDay> createState() => _QuoteOfDayState();
}

class _QuoteOfDayState extends State<QuoteOfDay> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => widget.onResume());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quote = widget.quote;
    if (quote == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'La phrase du jour',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          '« ${quote.text} »',
          style: const TextStyle(
            color: Colors.white,
            fontStyle: FontStyle.italic,
            height: 1.4,
          ),
        ),
        LinkLine(label: '${quote.author}, ${quote.work}', url: quote.url),
        const SizedBox(height: 12),
      ],
    );
  }
}
