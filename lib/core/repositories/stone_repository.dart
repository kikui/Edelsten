import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/models/model.dart';

class StoneRepository {
  StoneRepository({FirebaseFirestore? dataBase}) : _injectedDataBase = dataBase;

  final FirebaseFirestore? _injectedDataBase;

  // Lu au premier usage : l'appli doit démarrer même sans Firebase.
  CollectionReference<Map<String, dynamic>> get _stones =>
      (_injectedDataBase ?? FirebaseFirestore.instance).collection('stones');

  Future<List<Stone>> getAllStones() async {
    final snapshot = await _stones.get();
    return [
      for (final document in snapshot.docs)
        Stone.fromMap(document.id, document.data()),
    ];
  }

  /// La pierre et ses histoires, ou null si elle n'existe pas.
  Future<Stone?> getOneStone(String stoneId) async {
    final document = _stones.doc(stoneId);
    final data = (await document.get()).data();
    if (data == null) return null;
    final histories = await document.collection('histories').get();
    return Stone.fromMap(
      stoneId,
      data,
      histories: [
        for (final history in histories.docs) History.fromMap(history.data()),
      ],
    );
  }

  /// Renvoie false si une pierre porte déjà ce nom.
  Future<bool> createStoneData(Stone stone) async {
    if (await checkStoneAlreadyExist(stone.title)) return false;
    final document = await _stones.add(stone.toMap());
    for (final history in stone.histories) {
      await document.collection('histories').add(history.toMap());
    }
    return true;
  }

  Future<bool> checkStoneAlreadyExist(String title) async {
    final snapshot = await _stones
        .where('title', isEqualTo: title)
        .limit(1)
        .get();
    return snapshot.docs.isNotEmpty;
  }
}
