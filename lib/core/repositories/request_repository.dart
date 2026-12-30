import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/models/stone_request.dart';

/// Les pierres absentes du catalogue que la communauté demande, et mes
/// soutiens. Même principe que `FeelingRepository`.
///
/// Toute méthode échoue par une exception, sans rien changer.
abstract interface class RequestRepository {
  /// Vrai si la communauté est inventée : les écrans doivent le dire.
  bool get isSample;

  /// Les plus soutenues, [shown] au plus, et toutes celles que je soutiens, dans
  /// un ordre quelconque. Sans celles que j'ai signalées, ni celles que les
  /// signalements ont masquées (sauf si je les soutiens).
  Future<List<StoneRequest>> getRequests();

  static const int shown = 20;

  /// Celles que je soutiens.
  Future<List<StoneRequest>> getMine();

  /// Les identifiants de celles que je soutiens, tels que cet appareil les a
  /// retenus : ne demande jamais rien en ligne.
  Future<Set<String>> getAsked();

  /// Demande une pierre, ou soutient la demande qui existe déjà à ce nom, et la
  /// rend. Échoue par une [GoneException] si elle est masquée ou si je l'ai
  /// signalée, et autrement si j'en soutiens déjà [StoneRequest.maxSupported].
  Future<StoneRequest> support(String name);

  /// Retire mon soutien ; la demande disparaît si j'étais seul à la soutenir.
  Future<void> withdraw(StoneRequest request);

  /// Signale une demande que je ne soutiens pas, une fois par personne et sans
  /// retour : je ne la vois plus, et après [Feeling.maxReports] personnes, plus
  /// personne.
  Future<void> report(StoneRequest request);
}
