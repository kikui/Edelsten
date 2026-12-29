/// Une page dont viennent des données d'une fiche.
class Source {
  const Source({this.title = '', this.url = '', this.fields = const {}});

  Source.fromMap(Map<String, dynamic> data)
    : this(
        title: data['title'] as String? ?? '',
        url: data['url'] as String? ?? '',
        fields: {...data['fields'] as List? ?? const []}.cast<String>(),
      );

  final String title;
  final String url;

  /// Les données affirmées par cette page, sous leur nom dans le catalogue.
  final Set<String> fields;
}
