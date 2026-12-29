import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/comment_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_data.dart';

void main() {
  late FakeFirebaseFirestore dataBase;
  setUp(() async => dataBase = await fakeDataBase());

  group('StoneRepository', () {
    late StoneRepository repository;
    setUp(() => repository = StoneRepository(dataBase: dataBase));

    test('lit toutes les pierres', () async {
      final stones = await repository.getAllStones();
      expect(
        stones.map((stone) => stone.title),
        unorderedEquals(['Rubis', 'Émeraude', 'Quartz']),
      );
    });

    test('lit une pierre avec ses histoires', () async {
      final stone = await repository.getOneStone('ruby');
      expect(stone!.toMap(), ruby.toMap());
      expect(stone.histories.single.period, 'Moyen Âge');
    });

    test('renvoie null pour une pierre inconnue', () async {
      expect(await repository.getOneStone('inconnue'), isNull);
    });

    test('accepte une pierre aux champs manquants', () async {
      await dataBase.collection('stones').doc('x').set({'title': 'Jade'});
      final stone = await repository.getOneStone('x');
      expect(stone!.title, 'Jade');
      expect(stone.countries, isEmpty);
    });

    test('crée une pierre, mais pas deux fois', () async {
      const jade = Stone(
        id: '',
        title: 'Jade',
        histories: [History(title: 'Chine')],
      );
      expect(await repository.createStoneData(jade), isTrue);
      expect(await repository.createStoneData(jade), isFalse);
      final stones = await repository.getAllStones();
      final id = stones.singleWhere((stone) => stone.title == 'Jade').id;
      final created = await repository.getOneStone(id);
      expect(created!.histories.single.title, 'Chine');
    });
  });

  group('UserRepository', () {
    late UserRepository repository;
    setUp(
      () => repository = UserRepository(dataBase: dataBase, auth: fakeAuth()),
    );

    test('connecte et lit un utilisateur', () async {
      final id = await repository.loginUser(email: 'a@b.fr', password: 'x');
      final user = await repository.getUserData(id!);
      expect(user!.pseudo, pseudo);
      expect(user.favorites, ['emerald']);
    });

    test('renvoie null pour un utilisateur inconnu', () async {
      expect(await repository.getUserData('inconnu'), isNull);
    });

    test("crée les données d'un utilisateur et son grimoire", () async {
      await repository.createUserData(User(id: 'new', pseudo: 'Sacha'));
      expect((await repository.getUserData('new'))!.pseudo, 'Sacha');
      final books = await dataBase.collection('users/new/books').get();
      expect(books.docs.single['title'], 'Première page du grimoire');
    });

    test('ajoute et retire un favori', () async {
      final user = (await repository.getUserData(userId))!;
      await repository.addFavory(user, 'ruby');
      expect((await repository.getUserData(userId))!.favorites, [
        'emerald',
        'ruby',
      ]);
      final updated = (await repository.getUserData(userId))!;
      await repository.deleteFavory(updated, 'emerald');
      expect((await repository.getUserData(userId))!.favorites, ['ruby']);
    });

    test('ignore un favori dont la pierre a disparu', () async {
      final stones = await repository.getUserFavorites(['ruby', 'disparue']);
      expect(stones.single.title, 'Rubis');
    });
  });

  group('CommentRepository', () {
    late CommentRepository repository;
    setUp(() => repository = CommentRepository(dataBase: dataBase));

    test("ne lit que les commentaires de la pierre demandée", () async {
      expect(await repository.getComments('quartz').first, isEmpty);
      final comment = (await repository.getComments('ruby').first).single;
      expect(comment.user, 'Camille');
      expect(comment.date, DateTime(2020, 1, 2, 3, 4));
    });

    test('ajoute puis modifie un commentaire', () async {
      await repository.addComment(
        Comment(stoneId: 'quartz', user: pseudo, body: 'Joli'),
      );
      final comment = (await repository.getComments('quartz').first).single;
      comment.like.add(pseudo);
      await repository.updateComment(comment);
      final updated = (await repository.getComments('quartz').first).single;
      expect(updated.body, 'Joli');
      expect(updated.like, [pseudo]);
    });
  });
}
