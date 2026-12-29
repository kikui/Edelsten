import 'package:edelsten/core/helper/favory_helper.dart';
import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:flutter/widgets.dart';

/// Une liste de pierres avec sa recherche par nom et ses favoris.
abstract class StoneListModel extends BaseModel {
  StoneListModel() {
    filter.addListener(notifyListeners);
  }

  final FavoryHelper _favoryHelper = FavoryHelper();
  final TextEditingController filter = TextEditingController();

  List<Stone> stones = const [];
  bool searching = false;
  String? errorMessage;

  Future<List<Stone>> fetchStones();

  Future<void> loadStones() async {
    errorMessage = null;
    setState(ViewState.busy);
    try {
      stones = await fetchStones();
    } catch (_) {
      errorMessage = 'Catalogue indisponible, réessaye plus tard.';
    }
    setState(ViewState.idle);
  }

  List<Stone> get visibleStones {
    final query = filter.text.trim().toLowerCase();
    if (query.isEmpty) return stones;
    return stones
        .where((stone) => stone.title.toLowerCase().contains(query))
        .toList();
  }

  void toggleSearch() {
    searching = !searching;
    filter.clear();
    notifyListeners();
  }

  bool isFavory(String stoneId) => _favoryHelper.isFavory(stoneId);

  Future<void> toggleFavory(String stoneId) async {
    final saved = _favoryHelper.toggleFavory(stoneId);
    notifyListeners();
    await saved;
    notifyListeners();
  }

  /// Au retour d'une fiche, où les favoris ont pu changer.
  void refresh() => notifyListeners();

  @override
  void dispose() {
    filter.dispose();
    super.dispose();
  }
}
