/// Une citation du domaine public, avec la page où elle a été lue.
class Quote {
  const Quote({
    required this.text,
    required this.author,
    required this.work,
    required this.url,
  });

  Quote.fromMap(Map<String, dynamic> data)
    : this(
        text: data['text'] as String,
        author: data['author'] as String,
        work: data['work'] as String,
        url: data['url'] as String,
      );

  /// Mot pour mot ; « / » sépare deux vers, « … » au bord ou « […] » marque une
  /// coupe.
  final String text;
  final String author;

  /// L'œuvre, avec le traducteur s'il y en a un.
  final String work;
  final String url;
}
