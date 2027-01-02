import 'package:edelsten/core/gone_exception.dart';
import 'package:edelsten/core/models/correction.dart';
import 'package:edelsten/core/models/feeling.dart';
import 'package:edelsten/core/models/stone_field.dart';

/// Ce qui attend des approbations, parmi ce qui a été lu ; [more] : il y en a
/// peut-être de plus anciennes.
typedef PendingList = ({List<Correction> corrections, bool more});

/// Les corrections des fiches proposées par la communauté, et mes
/// approbations. Même principe que `FeelingRepository`.
///
/// Toute méthode échoue par une exception, sans rien changer.
abstract interface class CorrectionRepository {
  /// Vrai si la communauté est inventée : les écrans doivent le dire.
  bool get isSample;

  /// Celles d'une pierre, dans un ordre quelconque, sans celles que j'ai
  /// signalées ni celles que les signalements ont masquées (sauf les miennes).
  Future<List<Correction>> getCorrections(String stoneId);

  /// Celles que j'ai proposées et celles que j'approuve, sur toutes les pierres,
  /// dans un ordre quelconque, même une approbation dont la correction ne se
  /// montre plus ([Correction.gone]).
  Future<List<Correction>> getMine();

  /// Celles des autres qui attendent encore des approbations, sur toutes les
  /// pierres, sans celles que j'ai approuvées ou signalées : les plus récentes
  /// d'abord, parmi les [maxPending] dernières. [older] : lit d'abord les
  /// [maxPending] suivantes, et rend le tout ; toutes peuvent déjà avoir mon avis.
  Future<PendingList> getPending({bool older = false});

  static const int maxPending = 10;

  /// Les autres noms assez approuvés ([Correction.adopted]) de toutes les
  /// pierres, sans ceux que j'ai signalés : la recherche s'en sert.
  Future<List<Correction>> getAdoptedNames();

  /// Propose une correction. Échoue si j'en ai déjà une sur cette donnée : la
  /// supprimer d'abord, ses approbations ne valaient que pour elle. [license] :
  /// seulement pour une photo ([Correction.license]).
  Future<Correction> propose({
    required String stoneId,
    required StoneField field,
    required String value,
    required String source,
    required String author,
    String license = '',
  });

  /// Supprime une correction que j'ai proposée.
  Future<void> delete(Correction correction);

  /// Ajoute ou retire mon approbation de la correction d'un autre. Échoue par
  /// une [GoneException] si elle a disparu et que je l'ajoute.
  Future<void> setApproval(Correction correction, {required bool approved});

  /// Signale la correction d'un autre, une fois par personne et sans retour :
  /// je ne la vois plus, et après [Feeling.maxReports] personnes, plus personne.
  Future<void> report(Correction correction);
}
