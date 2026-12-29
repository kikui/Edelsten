import 'package:edelsten/core/models/stone.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/viewmodels/stone_list_model.dart';
import 'package:edelsten/locator.dart';

class StonesModel extends StoneListModel {
  final StoneRepository _stoneRepo = locator<StoneRepository>();

  @override
  Future<List<Stone>> fetchStones() => _stoneRepo.getAllStones();
}
