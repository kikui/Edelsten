import 'package:edelsten/core/repositories/comment_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/authentication_service.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:get_it/get_it.dart';

final GetIt locator = GetIt.instance;

/// Les dépôts peuvent être remplacés (tests, autre source de données).
void setupLocator({
  UserRepository? userRepository,
  StoneRepository? stoneRepository,
  CommentRepository? commentRepository,
}) {
  locator.registerLazySingleton(() => userRepository ?? UserRepository());
  locator.registerLazySingleton(() => stoneRepository ?? StoneRepository());
  locator.registerLazySingleton(() => commentRepository ?? CommentRepository());
  locator.registerLazySingleton(() => AuthenticationService());
  locator.registerFactory(() => FavoritesModel());
  locator.registerFactory(() => LoginModel());
  locator.registerFactory(() => RegisterModel());
  locator.registerFactory(() => StonesModel());
  locator.registerFactory(() => StoneModel());
  locator.registerFactory(() => CommentModel());
  locator.registerFactory(() => ParametersModel());
}
