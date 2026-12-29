class User {
  User({
    required this.id,
    required this.pseudo,
    this.administrator = false,
    List<String>? favorites,
  }) : favorites = favorites ?? [];

  final String id;
  final String pseudo;
  final bool administrator;

  /// Identifiants des pierres favorites.
  final List<String> favorites;

  @override
  String toString() => 'User($id, $pseudo)';
}
