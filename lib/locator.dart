import 'package:edelsten/core/online_build.dart';
import 'package:edelsten/core/repositories/correction_repository.dart';
import 'package:edelsten/core/repositories/draft_repository.dart';
import 'package:edelsten/core/repositories/feeling_repository.dart';
import 'package:edelsten/core/repositories/note_repository.dart';
import 'package:edelsten/core/repositories/quote_repository.dart';
import 'package:edelsten/core/repositories/request_repository.dart';
import 'package:edelsten/core/repositories/sample_correction_repository.dart';
import 'package:edelsten/core/repositories/sample_feeling_repository.dart';
import 'package:edelsten/core/repositories/sample_request_repository.dart';
import 'package:edelsten/core/repositories/stone_repository.dart';
import 'package:edelsten/core/repositories/user_repository.dart';
import 'package:edelsten/core/services/app_install.dart';
import 'package:edelsten/core/services/backup_files.dart';
import 'package:edelsten/core/services/commons_lookup.dart';
import 'package:edelsten/core/services/daily_quota.dart';
import 'package:edelsten/core/services/favorites_service.dart';
import 'package:edelsten/core/services/lacking_pictures.dart';
import 'package:edelsten/core/services/link_opener.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/core/services/stone_sharing.dart';
import 'package:edelsten/core/viewmodels/viewmodel.dart';
import 'package:get_it/get_it.dart';

final GetIt locator = GetIt.instance;

/// Les dépôts peuvent être remplacés (tests, autre source de données).
void setupLocator({
  UserRepository? userRepository,
  StoneRepository? stoneRepository,
  FeelingRepository? feelingRepository,
  CorrectionRepository? correctionRepository,
  RequestRepository? requestRepository,
  NoteRepository? noteRepository,
  DraftRepository? draftRepository,
  QuoteRepository? quoteRepository,
  LinkOpener? linkOpener,
  CommonsLookup? commonsLookup,
  StoneSharing? stoneSharing,
  BackupFiles? backupFiles,
  NetworkStatus? networkStatus,
  LackingPictures? lackingPictures,
  AppInstall? appInstall,
  DailyQuota? dailyQuota,
}) {
  locator.registerLazySingleton<LinkOpener>(() => linkOpener ?? openInBrowser);
  locator.registerLazySingleton<CommonsLookup>(
    () => commonsLookup ?? lookUpOnCommons,
  );
  locator.registerLazySingleton(() => stoneSharing ?? StoneSharing());
  locator.registerLazySingleton(() => networkStatus ?? NetworkStatus());
  locator.registerLazySingleton(
    () => lackingPictures ?? LackingPictures(locator<NetworkStatus>()),
  );
  locator.registerLazySingleton(() => appInstall ?? AppInstall());
  locator.registerLazySingleton(() => dailyQuota ?? DailyQuota());
  locator.registerLazySingleton(() => backupFiles ?? BackupFiles());
  locator.registerLazySingleton(() => userRepository ?? UserRepository());
  locator.registerLazySingleton(() => stoneRepository ?? StoneRepository());
  locator.registerLazySingleton<FeelingRepository>(
    () =>
        feelingRepository ??
        (isOnlineBuild ? _notGiven() : SampleFeelingRepository()),
  );
  locator.registerLazySingleton<CorrectionRepository>(
    () =>
        correctionRepository ??
        (isOnlineBuild ? _notGiven() : SampleCorrectionRepository()),
  );
  locator.registerLazySingleton<RequestRepository>(
    () =>
        requestRepository ??
        (isOnlineBuild ? _notGiven() : SampleRequestRepository()),
  );
  locator.registerLazySingleton(() => noteRepository ?? NoteRepository());
  locator.registerLazySingleton(() => draftRepository ?? DraftRepository());
  locator.registerLazySingleton(() => quoteRepository ?? QuoteRepository());
  locator.registerLazySingleton(() => FavoritesService());
  locator.registerFactory(() => HomeModel());
  locator.registerFactory(() => FeelingSearchModel());
  locator.registerFactory(() => FavoritesModel());
  locator.registerFactory(() => StonesModel());
  locator.registerFactory(() => StoneModel());
  locator.registerFactory(() => FeelingsModel());
  locator.registerFactory(() => CorrectionsModel());
  locator.registerFactory(() => PendingModel());
  locator.registerFactory(() => LatestFeelingsModel());
  locator.registerFactory(() => RequestsModel());
  locator.registerFactory(() => MyFeelingsModel());
  locator.registerFactory(() => NotesModel());
  locator.registerFactory(() => BackupModel());
}

/// `isOnlineBuild` ne garde aucun dépôt d'exemple : le montrer ferait passer
/// l'exemple pour vrai.
Never _notGiven() =>
    throw StateError('Version en ligne sans dépôt de la communauté');
