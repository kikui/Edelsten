import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/name_search.dart';
import 'package:edelsten/core/name_search.dart' as name_search;
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/services/favorites_service.dart';
import 'package:edelsten/core/stone_order.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/base_model.dart';
import 'package:edelsten/core/viewmodels/named_stones.dart';
import 'package:edelsten/locator.dart';
import 'package:flutter/widgets.dart';

/// Une liste de pierres avec sa recherche par nom, ses filtres, son ordre et ses
/// favoris.
abstract class StoneListModel extends BaseModel with NamedStones {
  StoneListModel() {
    filter.addListener(notifyListeners);
  }

  final FavoritesService favorites = locator<FavoritesService>();
  final FeelingRepository _feelingRepo = locator<FeelingRepository>();
  final TextEditingController filter = TextEditingController();
  final FocusNode searchFocus = FocusNode();
  final StoneFilters filters = StoneFilters();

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

  /// Parmi toutes les pierres : une pierre que les filtres cachent ne se fait pas
  /// remplacer par une autre au nom proche.
  NameSearch get _search => searchByName(stones, filter.text);

  List<Stone> get visibleStones => sortStones(
    _search.stones.where(filters.matches).toList(),
    order,
    _trends ?? const {},
  );

  /// Vrai si aucune pierre ne porte le nom cherché : [visibleStones] sont celles
  /// dont le nom s'en approche.
  bool get approximate => _search.approximate;

  /// L'autre nom par lequel la recherche trouve [stone], ou null.
  String? otherNameFound(Stone stone, [String? query]) =>
      name_search.otherNameFound(stone, query ?? filter.text);

  /// L'ordre de la liste.
  StoneOrder order = StoneOrder.name;

  /// Celui qui attend les tendances, ou null : la liste garde [order] d'ici là.
  StoneOrder? pendingOrder;

  /// Lues une seule fois par écran, et seulement s'il en a besoin.
  Map<String, StoneTrends>? _trends;
  Future<Map<String, StoneTrends>>? _reading;

  /// Null tant que [readTrends] n'a pas réussi.
  @protected
  Map<String, StoneTrends>? get trends => _trends;

  /// Demandées deux fois avant la réponse : la même lecture sert. Un échec se
  /// retente à la demande suivante.
  @protected
  Future<void> readTrends() async {
    if (_trends != null) return;
    try {
      _trends = await (_reading ??= _feelingRepo.getTrends());
    } catch (_) {
      _reading = null;
      rethrow;
    }
  }

  /// Vrai si la communauté est inventée.
  bool get isSample => _feelingRepo.isSample;

  /// Range la liste. Faux si les ressentis sont illisibles : l'ordre d'avant
  /// reste. Un autre choix fait entre-temps l'emporte.
  Future<bool> sortBy(StoneOrder wanted) async {
    if (wanted == StoneOrder.people && _trends == null) {
      if (pendingOrder == wanted) return true;
      pendingOrder = wanted;
      notifyListeners();
      try {
        await readTrends();
      } catch (_) {
        if (pendingOrder != wanted) return true;
        pendingOrder = null;
        notifyListeners();
        return false;
      }
      if (pendingOrder != wanted) return true;
    }
    order = wanted;
    pendingOrder = null;
    notifyListeners();
    return true;
  }

  /// Ce qui place [stone] là où elle est, à montrer sur sa carte ; null par nom.
  String? rankLabel(Stone stone) => switch (order) {
    StoneOrder.name => null,
    StoneOrder.hardness =>
      stone.hardness.isEmpty ? 'Dureté inconnue' : 'Dureté ${stone.hardness}',
    StoneOrder.people => switch (peopleOf(stone, _trends ?? const {})) {
      0 => 'Aucun ressenti',
      1 => '1 personne',
      final people => '$people personnes',
    },
  };

  /// Les noms à proposer pendant la frappe, parmi les pierres filtrées.
  List<Stone> suggestions(String query) =>
      suggestByName(stones, query, where: filters.matches);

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
    if (searching) readNames();
  }

  bool isFavory(String stoneId) => favorites.contains(stoneId);

  Future<void> toggleFavory(String stoneId) async {
    final saved = favorites.toggle(stoneId);
    notifyListeners();
    await saved;
    notifyListeners();
  }

  /// Au retour d'une fiche, où les favoris ont pu changer, et où j'ai pu dire
  /// mon ressenti : la fiche a alors relu les tendances, rien n'est lu ici.
  void refresh() {
    if (_trends != null) _trends = _feelingRepo.knownTrends ?? _trends;
    notifyListeners();
    // J'ai pu y approuver un autre nom.
    if (namesWanted) readNames();
  }

  @override
  void dispose() {
    // Une lecture encore attendue ne dira pas son échec sur un autre écran.
    pendingOrder = null;
    filter.dispose();
    searchFocus.dispose();
    super.dispose();
  }
}
