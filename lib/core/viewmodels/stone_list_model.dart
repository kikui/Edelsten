import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/services/favorites_service.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter/widgets.dart';

/// Une liste de pierres avec sa recherche par nom et ses favoris.
abstract class StoneListModel extends BaseModel {
  StoneListModel() {
    filter.addListener(notifyListeners);
  }

  final FavoritesService favorites = locator<FavoritesService>();
  final TextEditingController filter = TextEditingController();

  List<Stone> stones = const [];
  bool searching = false;
  String? errorMessage;

  Future<List<Stone>> fetchStones();

  Future<void> loadStones() async {
    errorMessage = null;
    setState(ViewState.busy);
    try {
      // Sans les favoris, le catalogue reste lisible.
      await favorites.load();
      stones = await fetchStones();
    } catch (_) {
      errorMessage = 'Pierres indisponibles, réessaye plus tard.';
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

  bool isFavory(String stoneId) => favorites.contains(stoneId);

  Future<void> toggleFavory(String stoneId) async {
    final saved = favorites.toggle(stoneId);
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
