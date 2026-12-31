import 'package:edelsten/core/commons_file.dart';

/// Une photo et son crédit, que sa licence demande d'afficher.
class StonePicture {
  const StonePicture({
    required this.file,
    this.author = '',
    this.license = '',
    this.url = '',
  });

  StonePicture.commons(
    CommonsFile photo, {
    required String author,
    required String license,
  }) : this(
         file: photo.image,
         author: author,
         license: license,
         url: photo.url,
       );

  StonePicture.fromMap(Map<String, dynamic> data)
    : this(
        file: data['file'] as String,
        author: data['author'] as String? ?? '',
        license: data['license'] as String? ?? '',
        url: data['url'] as String? ?? '',
      );

  /// Adresse web, ou chemin d'une image livrée (`assets/…`).
  final String file;

  static final RegExp _shipped = RegExp(r'^assets/images/stones/([^/]+)\.jpg$');

  /// La même photo en plus léger, faite par `tool/vignettes.sh` pour celles
  /// qui sont livrées. Une autre n'en a pas : elle-même.
  String get thumbnail => _lighter('thumbnails');

  /// Son centre, carré et bien plus léger encore, pour une petite carte.
  String get miniature => _lighter('miniatures');

  String _lighter(String folder) => file.replaceFirstMapped(
    _shipped,
    (match) => 'assets/images/$folder/${match[1]}.webp',
  );

  final String author;
  final String license;

  /// La page d'origine de la photo.
  final String url;
}
