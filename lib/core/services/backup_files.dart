import 'dart:convert';

import 'package:edelsten/core/models/backup.dart';
import 'package:file_selector/file_selector.dart' show openFile;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

/// Écrit un fichier là où la personne le veut, et lit celui qu'elle choisit.
/// L'appli elle-même ne l'envoie nulle part.
class BackupFiles {
  /// Bien plus que ce qu'un navigateur garde pour l'appli : au-delà, c'est un
  /// autre fichier (une vidéo…), à ne pas charger en mémoire.
  static const int maxBytes = 20 * 1024 * 1024;

  /// Sur le web, le télécharge. Ailleurs, ouvre le menu du téléphone, où
  /// choisir où le ranger ; faux si on le referme. [origin] : le bouton, d'où
  /// part ce menu sur un iPad.
  Future<bool> save(String name, String content, {Rect? origin}) async {
    final file = XFile.fromData(
      Uint8List.fromList(utf8.encode(content)),
      mimeType: 'application/json',
      name: name,
    );
    if (kIsWeb) {
      await file.saveTo(name);
      return true;
    }
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [file],
        fileNameOverrides: [name],
        sharePositionOrigin: origin,
      ),
    );
    return result.status != ShareResultStatus.dismissed;
  }

  /// Le contenu du fichier choisi, ou null si on renonce. Un vieux navigateur
  /// ne dit pas qu'on a renoncé : la réponse n'arrive alors jamais.
  Future<Uint8List?> pick() async {
    // Tous les fichiers : certains téléphones ne reconnaissent pas le type
    // « json » et griseraient le bon. Le contenu est vérifié ensuite.
    final file = await openFile();
    if (file == null) return null;
    if (await file.length() > maxBytes) throw BackupProblem.unreadable;
    return file.readAsBytes();
  }
}
