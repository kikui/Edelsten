class History {
  const History({this.title = '', this.period = '', this.description = ''});

  History.fromMap(Map<String, dynamic> data)
    : this(
        title: data['title'] as String? ?? '',
        period: data['period'] as String? ?? '',
        description: data['description'] as String? ?? '',
      );

  final String title;
  final String period;
  final String description;

  Map<String, dynamic> toMap() => {
    'title': title,
    'period': period,
    'description': description,
  };
}
