import 'package:edelsten/core/models/history.dart';

class Stone {
  const Stone({
    required this.id,
    required this.title,
    this.overview = '',
    this.ethymology = '',
    this.description = '',
    this.hardness = '',
    this.group = '',
    this.cristallineSystem = '',
    this.chemicalComposition = '',
    this.defaultPicture = '',
    this.countries = const [],
    this.pictures = const [],
    this.histories = const [],
  });

  /// Seuls `id` et `title` sont obligatoires.
  Stone.fromMap(Map<String, dynamic> data)
    : this(
        id: data['id'] as String,
        title: data['title'] as String,
        overview: data['overview'] as String? ?? '',
        ethymology: data['ethymology'] as String? ?? '',
        description: data['description'] as String? ?? '',
        hardness: data['hardness'] as String? ?? '',
        group: data['group'] as String? ?? '',
        cristallineSystem: data['cristallineSystem'] as String? ?? '',
        chemicalComposition: data['chemicalComposition'] as String? ?? '',
        defaultPicture: data['defaultPicture'] as String? ?? '',
        countries: List<String>.from(data['countries'] as List? ?? const []),
        pictures: List<String>.from(data['pictures'] as List? ?? const []),
        histories: [
          for (final history in data['histories'] as List? ?? const [])
            History.fromMap(history as Map<String, dynamic>),
        ],
      );

  final String id;
  final String title;
  final String overview;
  final String ethymology;
  final String description;
  final String hardness;
  final String group;
  final String cristallineSystem;
  final String chemicalComposition;

  /// Adresse web, ou chemin d'une image livrée (`assets/…`).
  final String defaultPicture;
  final List<String> countries;
  final List<String> pictures;
  final List<History> histories;

  @override
  String toString() => 'Stone($id, $title)';
}
