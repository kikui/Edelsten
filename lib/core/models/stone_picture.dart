/// Une photo et son crédit, que sa licence demande d'afficher.
class StonePicture {
  const StonePicture({
    required this.file,
    this.author = '',
    this.license = '',
    this.url = '',
  });

  StonePicture.fromMap(Map<String, dynamic> data)
    : this(
        file: data['file'] as String,
        author: data['author'] as String? ?? '',
        license: data['license'] as String? ?? '',
        url: data['url'] as String? ?? '',
      );

  /// Adresse web, ou chemin d'une image livrée (`assets/…`).
  final String file;
  final String author;
  final String license;

  /// La page d'origine de la photo.
  final String url;
}
