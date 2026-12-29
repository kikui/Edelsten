import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;

typedef _Document = DocumentReference<Map<String, dynamic>>;

class UserRepository {
  UserRepository({FirebaseFirestore? dataBase, FirebaseAuth? auth})
    : _injectedDataBase = dataBase,
      _injectedAuth = auth;

  final FirebaseFirestore? _injectedDataBase;
  final FirebaseAuth? _injectedAuth;

  // Lus au premier usage : l'appli doit démarrer même sans Firebase.
  FirebaseFirestore get _dataBase =>
      _injectedDataBase ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _injectedAuth ?? FirebaseAuth.instance;

  /// Renvoie l'identifiant de l'utilisateur connecté.
  Future<String?> loginUser({
    required String email,
    required String password,
  }) async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return result.user?.uid;
  }

  Future<void> logout() => _auth.signOut();

  /// Renvoie l'identifiant du compte créé.
  Future<String?> registerUser({
    required String email,
    required String password,
  }) async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    return result.user?.uid;
  }

  _Document _userDocument(String userId) =>
      _dataBase.collection('users').doc(userId);

  _Document _stoneDocument(String stoneId) =>
      _dataBase.collection('stones').doc(stoneId);

  Future<void> createUserData(User user) async {
    final document = _userDocument(user.id);
    await document.set({
      'pseudo': user.pseudo,
      'administrator': false,
      'favorites': <dynamic>[],
    });
    await document
        .collection('books')
        .add(const Book(title: 'Première page du grimoire').toMap());
  }

  Stream<User?> getUserDataStream(String userId) =>
      _userDocument(userId).snapshots().map(_toUser);

  Future<User?> getUserData(String userId) async =>
      _toUser(await _userDocument(userId).get());

  User? _toUser(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data();
    if (data == null) return null;
    final favorites = data['favorites'] as List? ?? const [];
    return User(
      id: snapshot.id,
      pseudo: data['pseudo'] as String? ?? '',
      administrator: data['administrator'] as bool? ?? false,
      favorites: [
        for (final reference in favorites.whereType<DocumentReference>())
          reference.id,
      ],
    );
  }

  /// Les pierres favorites ; celles qui n'existent plus sont ignorées.
  Future<List<Stone>> getUserFavorites(List<String> stoneIds) async {
    final snapshots = await Future.wait(
      stoneIds.map((id) => _stoneDocument(id).get()),
    );
    return [
      for (final snapshot in snapshots)
        if (snapshot.data() case final data?) Stone.fromMap(snapshot.id, data),
    ];
  }

  Future<void> addFavory(User user, String stoneId) =>
      _saveFavorites(user.id, {...user.favorites, stoneId});

  Future<void> deleteFavory(User user, String stoneId) =>
      _saveFavorites(user.id, {...user.favorites}..remove(stoneId));

  Future<void> _saveFavorites(String userId, Set<String> stoneIds) =>
      _userDocument(userId)
          .update({'favorites': stoneIds.map(_stoneDocument).toList()});
}
