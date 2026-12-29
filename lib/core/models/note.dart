/// Une note personnelle, gardée sur l'appareil et jamais publiée.
class Note {
  const Note({
    required this.id,
    required this.text,
    required this.updated,
    this.stoneId,
  });

  factory Note.fromMap(Map<String, dynamic> data) => Note(
    id: data['id'] as String,
    text: data['text'] as String,
    updated: DateTime.parse(data['updated'] as String),
    stoneId: data['stoneId'] as String?,
  );

  final String id;
  final String text;

  /// Dernier enregistrement.
  final DateTime updated;

  /// La pierre dont elle parle, ou null.
  final String? stoneId;

  Map<String, dynamic> toMap() => {
    'id': id,
    'text': text,
    'updated': updated.toIso8601String(),
    'stoneId': ?stoneId,
  };
}
