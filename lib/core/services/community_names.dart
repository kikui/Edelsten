import 'package:edelsten/core/community_names.dart';
import 'package:edelsten/core/models/correction.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/locator.dart';

/// Les noms que la communauté a donnés aux pierres, prêts pour la recherche ;
/// null s'ils sont illisibles : elle se passe alors d'eux.
Future<List<Correction>?> readCommunityNames() async {
  try {
    final catalog = await locator<StoneRepository>().getAllStones();
    final proposals = await locator<CorrectionRepository>().getAdoptedNames();
    return usableNames(catalog, proposals);
  } catch (_) {
    return null;
  }
}
