import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/name_search.dart';
import 'package:edelsten/core/services/favorites_service.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter/widgets.dart';

/// Une liste de pierres avec sa recherche par nom, ses filtres et ses favoris.
abstract class StoneListModel extends BaseModel {
  StoneListModel() {
    filter.addListener(notifyListeners);
  }

  final FavoritesService favorites = locator<FavoritesService>();
  final TextEditingController filter = TextEditingController();
  final FocusNode searchFocus = FocusNode();
  final StoneFilters filters = StoneFilters();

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

  Iterable<Stone> get _filteredStones => stones.where(filters.matches);

  List<Stone> get visibleStones => searchByName(_filteredStones, filter.text);

  /// Les noms à proposer pendant la frappe, parmi les pierres filtrées.
  List<Stone> suggestions(String query) =>
      suggestByName(_filteredStones, query);

  /// Seulement les choix qui existent parmi les pierres de l'écran.
  List<StoneColor> get availableColors => [
    for (final color in StoneColor.values)
      if (stones.any((stone) => stone.colors.contains(color))) color,
  ];

  List<HardnessLevel> get availableHardness => [
    for (final level in HardnessLevel.values)
      if (stones.any(level.matches)) level,
  ];

  List<String> get availableFamilies => {
    for (final stone in stones)
      if (stone.group.isNotEmpty) stone.group,
  }.toList()..sort(_byName);

  List<String> get availableCountries =>
      {for (final stone in stones) ...stone.wholeCountries}.toList()
        ..sort(_byName);

  /// Les [limit] pays d'où viennent le plus de pierres de l'écran, par nom.
  List<String> mainCountries(int limit) {
    final counts = <String, int>{};
    for (final country in stones.expand((stone) => stone.wholeCountries)) {
      counts[country] = (counts[country] ?? 0) + 1;
    }
    final ranked = availableCountries
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : _byName(a, b);
      });
    return ranked.take(limit).toList()..sort(_byName);
  }

  static int _byName(String a, String b) =>
      searchKey(a).compareTo(searchKey(b));

  /// Ajoute ou retire [value] d'une catégorie de [filters].
  void toggleFilter<T>(Set<T> selected, T value) {
    if (!selected.remove(value)) selected.add(value);
    notifyListeners();
  }

  void clearFilters() {
    filters.clear();
    notifyListeners();
  }

  void toggleSearch() {
    searching = !searching;
    filter.clear();
    // Même si le bouton de recherche a été choisi au clavier.
    if (searching) searchFocus.requestFocus();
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
    searchFocus.dispose();
    super.dispose();
  }
}
