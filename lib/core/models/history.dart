class History {
  const History({
    this.title = '',
    this.period = '',
    this.description = '',
    this.source = '',
  });

  History.fromMap(Map<String, dynamic> data)
    : this(
        title: data['title'] as String? ?? '',
        period: data['period'] as String? ?? '',
        description: data['description'] as String? ?? '',
        source: data['source'] as String? ?? '',
      );

  final String title;
  final String period;
  final String description;

  /// L'adresse de la page qui la raconte, une de celles de la fiche.
  final String source;
}
