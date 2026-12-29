import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:material_ui/material_ui.dart';

/// Recherche en haut, puis les pierres, ou ce qui explique leur absence.
class StoneListPage<T extends StoneListModel> extends StatelessWidget {
  const StoneListPage({
    super.key,
    required this.builder,
    required this.emptyMessage,
  });

  final Widget Function(T model) builder;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return BaseView<T>(
      onModelReady: (model) => model.loadStones(),
      builder: (context, model, child) => Scaffold(
        body: GradientBackground(
          child: Column(
            children: [
              SearchWidget(model: model),
              Expanded(child: _content(model)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(T model) {
    if (model.state == ViewState.busy) {
      return const Center(child: CircularProgressIndicator());
    }
    final message =
        model.errorMessage ??
        (model.stones.isEmpty
            ? emptyMessage
            : model.visibleStones.isEmpty
            ? 'Aucune pierre à ce nom.'
            : null);
    return message == null
        ? builder(model)
        : Center(child: MessageText(message));
  }
}
