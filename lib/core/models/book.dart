class Book {
  const Book({required this.title, this.body = ''});

  final String title;
  final String body;

  Map<String, dynamic> toMap() => {'title': title, 'body': body};
}
