import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/models/model.dart';
import 'package:edelsten/core/repositories/comment_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/locator.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';

const userId = 'user-1';
const pseudo = 'Alix';

const ruby = Stone(
  id: 'ruby',
  title: 'Rubis',
  overview: 'La pierre rouge',
  ethymology: 'Du latin ruber, rouge',
  description: 'Une variété rouge de corindon.',
  hardness: '9',
  group: 'Oxydes',
  cristallineSystem: 'Trigonal',
  chemicalComposition: 'Al2O3',
  defaultPicture: 'assets/images/ruby.jpg',
  countries: ['Birmanie', 'Mozambique'],
  pictures: ['assets/images/ruby.jpg'],
);
const emerald = Stone(
  id: 'emerald',
  title: 'Émeraude',
  overview: 'La pierre verte',
  defaultPicture: 'assets/images/emerald.jpg',
);
const quartz = Stone(id: 'quartz', title: 'Quartz', overview: 'La commune');

/// Une base en mémoire : trois pierres, un compte, un commentaire.
Future<FakeFirebaseFirestore> fakeDataBase() async {
  final dataBase = FakeFirebaseFirestore();
  final stones = dataBase.collection('stones');
  for (final stone in [ruby, emerald, quartz]) {
    await stones.doc(stone.id).set(stone.toMap());
  }
  await stones
      .doc(ruby.id)
      .collection('histories')
      .add(
        const History(
          title: 'Couronnes',
          period: 'Moyen Âge',
          description: 'Porté par les rois.',
        ).toMap(),
      );
  await dataBase.collection('users').doc(userId).set({
    'pseudo': pseudo,
    'administrator': false,
    'favorites': [stones.doc(emerald.id)],
  });
  await dataBase.collection('comments').doc('comment-1').set({
    'title': 'Avis',
    'stoneId': ruby.id,
    'user': 'Camille',
    'body': 'Magnifique !',
    'date': Timestamp.fromDate(DateTime(2020, 1, 2, 3, 4)),
    'like': <String>[],
    'dislike': <String>[],
    'request': false,
  });
  return dataBase;
}

MockFirebaseAuth fakeAuth() =>
    MockFirebaseAuth(mockUser: MockUser(uid: userId));

Future<FakeFirebaseFirestore> setupFakeLocator() async {
  final dataBase = await fakeDataBase();
  setupLocator(
    userRepository: UserRepository(dataBase: dataBase, auth: fakeAuth()),
    stoneRepository: StoneRepository(dataBase: dataBase),
    commentRepository: CommentRepository(dataBase: dataBase),
  );
  return dataBase;
}
