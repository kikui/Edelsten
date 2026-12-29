import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/views/base_view.dart';
import 'package:edelsten/views/widgets/common/common.dart';
import 'package:edelsten/views/widgets/stones/stone_filters_sheet.dart';
import 'package:edelsten/views/widgets/stones/stone_search_bar.dart';
import 'package:material_ui/material_ui.dart';

/// Recherche et filtres en haut, puis les pierres, ou ce qui explique leur absence.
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
      onReturn: (model) => model.refresh(),
      builder: (context, model, child) => Scaffold(
        body: GradientBackground(
          child: Column(
            children: [
              StoneSearchBar(model: model),
              ActiveFilters(model: model),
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
            ? (model.filters.count == 0
                  ? 'Aucune pierre à ce nom.'
                  : 'Aucune pierre ne correspond.')
            : null);
    return message == null
        ? builder(model)
        : Center(child: MessageText(message));
  }
}
