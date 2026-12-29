import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/comment_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/authentication_service.dart';
import 'package:edelsten/core/view_state.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:edelsten/locator.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_data.dart';

/// Lit la base, mais refuse toute écriture et toute connexion.
class _ReadOnlyUsers extends UserRepository {
  _ReadOnlyUsers({super.dataBase}) : super(auth: fakeAuth());

  String? loginError;

  @override
  Future<String?> loginUser({
    required String email,
    required String password,
  }) async {
    if (loginError case final code?) throw FirebaseAuthException(code: code);
    return userId;
  }

  @override
  Future<void> addFavory(User user, String stoneId) async =>
      throw StateError('hors ligne');

  @override
  Future<void> deleteFavory(User user, String stoneId) async =>
      throw StateError('hors ligne');
}

class _OfflineComments extends CommentRepository {
  _OfflineComments({super.dataBase});

  @override
  Future<void> addComment(Comment comment) async =>
      throw StateError('hors ligne');

  @override
  Future<void> updateComment(Comment comment) async =>
      throw StateError('hors ligne');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => locator.reset());

  group('avec la base', () {
    late FakeFirebaseFirestore dataBase;
    setUp(() async => dataBase = await setupFakeLocator());

    test('la recherche se resserre puis se rouvre', () async {
      final model = StonesModel();
      await model.loadStones();
      expect(model.visibleStones, hasLength(3));
      model.filter.text = 'rub';
      expect(model.visibleStones.single.title, 'Rubis');
      model.filter.text = 'r';
      expect(model.visibleStones, hasLength(3));
      model.filter.text = 'zzz';
      expect(model.visibleStones, isEmpty);
    });

    test('un favori est enregistré, et suivi par la liste', () async {
      final auth = locator<AuthenticationService>();
      expect(await auth.login('a@b.fr', 'secret'), isTrue);
      final model = StonesModel();
      await model.loadStones();
      expect(model.isFavory('emerald'), isTrue);
      expect(model.isFavory('ruby'), isFalse);

      await model.toggleFavory('ruby');
      expect(model.isFavory('ruby'), isTrue);

      final favorites = FavoritesModel();
      await favorites.loadStones();
      expect(favorites.stones, hasLength(2));
    });

    test("l'inscription crée le compte et connecte", () async {
      final model = RegisterModel();
      expect(await model.register(), isFalse);
      expect(model.errorMessage, contains('champs vides'));

      model.emailController.text = 'sacha@example.com';
      model.usernameController.text = 'Sacha';
      model.passwordController.text = 'secret';
      model.passwordCheckerController.text = 'autre';
      expect(await model.register(), isFalse);
      expect(model.errorMessage, contains('ne correspondent pas'));

      model.passwordCheckerController.text = 'secret';
      expect(await model.register(), isTrue);
      expect(locator<AuthenticationService>().user!.pseudo, 'Sacha');
    });

    test('la déconnexion oublie utilisateur et favoris', () async {
      final auth = locator<AuthenticationService>();
      await auth.login('a@b.fr', 'secret');
      expect(await ParametersModel().logout(), isTrue);
      expect(auth.user, isNull);

      // Un changement dans la base ne doit pas le reconnecter.
      await dataBase.doc('users/$userId').update({'pseudo': 'Autre'});
      await pumpEventQueue();
      expect(auth.user, isNull);
    });

    test('un écran fermé pendant le chargement ne casse rien', () async {
      final model = StoneModel();
      final loading = model.getStone('ruby');
      model.dispose();
      await loading;
    });
  });

  group('base en panne', () {
    test('sans Firebase, la liste explique et ne plante pas', () async {
      setupLocator();
      final model = StonesModel();
      await model.loadStones();
      expect(model.state, ViewState.idle);
      expect(model.errorMessage, contains('indisponible'));
    });

    test('un favori ou un commentaire refusé est annulé', () async {
      final dataBase = await fakeDataBase();
      setupLocator(
        userRepository: _ReadOnlyUsers(dataBase: dataBase),
        stoneRepository: StoneRepository(dataBase: dataBase),
        commentRepository: _OfflineComments(dataBase: dataBase),
      );
      await locator<AuthenticationService>().login('a@b.fr', 'secret');

      final stones = StonesModel();
      await stones.toggleFavory('ruby');
      await stones.toggleFavory('emerald');
      expect(stones.isFavory('ruby'), isFalse);
      expect(stones.isFavory('emerald'), isTrue);

      final comments = CommentModel()..getComments('ruby');
      await pumpEventQueue();
      final comment = comments.comments.single;
      expect(await comments.toggleVote(comment, Vote.like), isFalse);
      expect(comment.like, isEmpty);

      comments.messageBarController.text = 'Perdu ?';
      expect(await comments.sendMessage('ruby'), isFalse);
      expect(comments.messageBarController.text, 'Perdu ?');
      comments.dispose();
    });

    test('une connexion refusée dit pourquoi', () async {
      final users = _ReadOnlyUsers(dataBase: await fakeDataBase());
      setupLocator(userRepository: users);
      final model = LoginModel();
      expect(await model.login(), isFalse);
      expect(model.errorMessage, contains('invalide'));

      model.emailController.text = 'a@b.fr';
      model.passwordController.text = 'faux';
      users.loginError = 'invalid-credential';
      expect(await model.login(), isFalse);
      expect(model.errorMessage, contains('mot de passe est faux'));

      users.loginError = 'network-request-failed';
      expect(await model.login(), isFalse);
      expect(model.errorMessage, contains('base de données'));
    });
  });
}
