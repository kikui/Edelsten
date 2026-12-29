class Comment {
  Comment({
    this.id = '',
    this.title = '',
    required this.stoneId,
    required this.user,
    required this.body,
    DateTime? date,
    List<String>? like,
    List<String>? dislike,
    this.request = false,
  }) : date = date ?? DateTime.now(),
       like = like ?? [],
       dislike = dislike ?? [];

  /// Vide tant que le commentaire n'est pas enregistré.
  final String id;
  final String title;
  final String stoneId;

  /// Pseudo de l'auteur.
  final String user;
  final String body;
  final DateTime date;

  /// Pseudos de ceux qui aiment, ou non.
  final List<String> like;
  final List<String> dislike;
  final bool request;

  @override
  String toString() => 'Comment($id, $stoneId, $user)';
}
