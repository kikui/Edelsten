import 'package:edelsten/core/commons_file.dart';
import 'package:edelsten/core/countries.dart';
import 'package:edelsten/core/models/history.dart';
import 'package:edelsten/core/models/source.dart';
import 'package:edelsten/core/models/stone_color.dart';
import 'package:edelsten/core/models/stone_picture.dart';

class Stone {
  const Stone({
    required this.id,
    required this.title,
    this.otherNames = const [],
    this.communityNames = const [],
    this.added,
    this.overview = '',
    this.ethymology = '',
    this.description = '',
    this.colors = const [],
    this.hardness = '',
    this.group = '',
    this.cristallineSystem = '',
    this.chemicalComposition = '',
    this.countries = const [],
    this.pictures = const [],
    this.histories = const [],
    this.sources = const [],
  });

  /// Seuls `id` et `title` sont obligatoires.
  Stone.fromMap(Map<String, dynamic> data)
    : this(
        id: data['id'] as String,
        title: data['title'] as String,
        otherNames: List<String>.from(data['otherNames'] as List? ?? const []),
        added: _day(data['added'] as String?),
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
        countries: List<String>.from(data['countries'] as List? ?? const []),
        pictures: [
          for (final picture in data['pictures'] as List? ?? const [])
            StonePicture.fromMap(picture as Map<String, dynamic>),
        ],
        histories: [
          for (final history in data['histories'] as List? ?? const [])
            History.fromMap(history as Map<String, dynamic>),
        ],
        sources: [
          for (final source in data['sources'] as List? ?? const [])
            Source.fromMap(source as Map<String, dynamic>),
        ],
      );

  /// « 2026-12-29 » : un jour, sans heure ni fuseau.
  static DateTime? _day(String? date) =>
      date == null ? null : DateTime.parse('${date}T00:00:00Z');

  final String id;
  final String title;

  /// Les autres noms courants, pour la trouver aussi par eux : « Schorl » pour
  /// la tourmaline noire. Jamais le nom d'une autre pierre du catalogue.
  final List<String> otherNames;

  /// Ceux que la communauté a proposés et approuvés : la recherche les connaît
  /// aussi, mais ils ne sont pas parmi les faits sourcés de la fiche. Vide tant
  /// qu'ils ne sont pas lus (voir `addNames`).
  final List<String> communityNames;

  /// Tous ceux, hors [title], par lesquels la trouver.
  List<String> get searchNames =>
      communityNames.isEmpty ? otherNames : [...otherNames, ...communityNames];

  /// La même, avec [names] pour [communityNames].
  Stone withCommunityNames(List<String> names) => Stone(
    id: id,
    title: title,
    otherNames: otherNames,
    communityNames: names,
    added: added,
    overview: overview,
    ethymology: ethymology,
    description: description,
    colors: colors,
    hardness: hardness,
    group: group,
    cristallineSystem: cristallineSystem,
    chemicalComposition: chemicalComposition,
    countries: countries,
    pictures: pictures,
    histories: histories,
    sources: sources,
  );

  /// Le jour de son entrée au catalogue, à minuit UTC.
  final DateTime? added;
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

  /// La provenance telle qu'affichée : des pays, parfois une région
  /// (« Sardaigne »). Pour comparer à un pays : [wholeCountries].
  final List<String> countries;

  /// La première est celle de la liste et du haut de la fiche.
  final List<StonePicture> pictures;
  final List<History> histories;
  final List<Source> sources;

  /// Vrai si cette photo de Commons est déjà livrée ; null : pas une photo.
  bool hasPicture(CommonsFile? photo) =>
      photo != null &&
      pictures.any((picture) => CommonsFile.parse(picture.url) == photo);

  /// Les données qui doivent chacune avoir une source.
  static const sourcedFields = [
    'description',
    'ethymology',
    'colors',
    'hardness',
    'group',
    'cristallineSystem',
    'chemicalComposition',
    'countries',
  ];

  /// Celle qui n'existe pas pour toutes les pierres, mais veut alors une source.
  static const otherNamesField = 'otherNames';

  /// Les pays de [countries], chacun une fois, les régions sous le leur.
  Set<String> get wholeCountries => countries.map(countryOf).toSet();

  /// La photo en entier, pour la fiche.
  String get defaultPicture => pictures.isEmpty ? '' : pictures.first.file;

  /// La même en léger, pour les listes : bien moins à télécharger sur le web.
  String get thumbnail => pictures.isEmpty ? '' : pictures.first.thumbnail;

  /// Son centre, carré, pour un emplacement de 64 points au plus.
  String get miniature => pictures.isEmpty ? '' : pictures.first.miniature;

  /// Les renvois vers [sources] d'une donnée : « [1][2] », ou rien.
  String marksFor(String field) => [
    for (final (index, source) in sources.indexed)
      if (source.fields.contains(field)) '[${index + 1}]',
  ].join();

  /// Le renvoi d'une histoire, ou rien.
  String marksForHistory(History history) {
    final index = sources.indexWhere((source) => source.url == history.source);
    return index < 0 ? '' : '[${index + 1}]';
  }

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
