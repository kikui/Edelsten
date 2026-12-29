import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/views/widgets/common/message_text.dart';
import 'package:edelsten/views/widgets/common/title_content.dart';
import 'package:material_ui/material_ui.dart';

class HistoriesStoneWidget extends StatelessWidget {
  const HistoriesStoneWidget({super.key, required this.stone});

  final Stone stone;

  @override
  Widget build(BuildContext context) {
    final histories = stone.histories;
    if (histories.isEmpty) {
      return const Center(child: MessageText('Aucune histoire.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: histories.length,
      separatorBuilder: (_, _) => const SizedBox(height: 15),
      itemBuilder: (context, index) {
        final history = histories[index];
        return TitleAndDescription(
          title: [
            history.title,
            history.period,
          ].where((text) => text.isNotEmpty).join(' - '),
          content: history.description,
          mark: stone.marksForHistory(history),
        );
      },
    );
  }
}
