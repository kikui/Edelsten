import 'package:edelsten/core/models/history.dart';
import 'package:edelsten/core/models/stone_color.dart';

class Stone {
  const Stone({
    required this.id,
    required this.title,
    this.overview = '',
    this.ethymology = '',
    this.description = '',
    this.colors = const [],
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
        colors: [
          for (final color in data['colors'] as List? ?? const [])
            StoneColor.values.byName(color as String),
        ],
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
  final List<StoneColor> colors;

  /// Sur l'échelle de Mohs, tel qu'affiché : « 7 » ou « 7,5 à 8 ».
  final String hardness;

  /// La famille, au sens des filtres : « Silicates », « Oxydes »…
  final String group;
  final String cristallineSystem;
  final String chemicalComposition;

  /// Adresse web, ou chemin d'une image livrée (`assets/…`).
  final String defaultPicture;
  final List<String> countries;
  final List<String> pictures;
  final List<History> histories;

  /// Les bornes de [hardness], ou null si elle ne contient aucun nombre.
  ({double min, double max})? get hardnessRange {
    final values = [
      for (final match in RegExp(r'\d+(?:[.,]\d+)?').allMatches(hardness))
        double.parse(match[0]!.replaceAll(',', '.')),
    ];
    return values.isEmpty ? null : (min: values.first, max: values.last);
  }

  @override
  String toString() => 'Stone($id, $title)';
}
