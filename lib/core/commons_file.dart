import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:edelsten/core/models/correction.dart';

/// Une photo de Wikimedia Commons, connue par son seul nom : sa page et son
/// image s'en déduisent. Une image montrée est donc toujours celle de la page
/// citée, sans rien demander à Commons.
class CommonsFile {
  const CommonsFile._(this.name);

  /// Avec des « _ » à la place des espaces : `Quartz,_Tibet.jpg`.
  final String name;

  /// Commons ne sert que certaines largeurs. Une photo moins large arrive telle
  /// quelle, à la même adresse.
  static const int width = 960;

  /// Il faut plus large pour proposer une photo. Pas 960 : bien des photos de
  /// minéraux ne les ont pas.
  static const int minWidth = 500;

  /// L'adresse à publier. Écrit pour Dart et pour `firebase/firestore.rules` à
  /// la fois, comme `TextProblem.pattern`.
  static const String pattern =
      'https://commons[.]wikimedia[.]org/wiki/File:[A-Za-z0-9_.!~*()%-]+'
      '[.]([Jj][Pp][Ee]?[Gg]|[Pp][Nn][Gg])';

  /// Les licences qui ne demandent qu'un crédit, comme pour les photos livrées.
  /// Même motif dans les règles.
  static const String licensePattern =
      '(CC0|Domaine public|CC BY(-SA)? [1-4][.][0-9]( [a-z]{2,4})?)';

  static final RegExp _valid = RegExp('^$pattern\$');
  static final RegExp _license = RegExp('^$licensePattern\$');
  static final RegExp _page = RegExp(r'^/wiki/[^:/]+:([^/]+)$');
  static final RegExp _viewer = RegExp(r'^/media/[^:/]+:([^/]+)$');
  static final RegExp _image = RegExp(
    r'^/wikipedia/commons/(?:thumb/)?[0-9a-f]/[0-9a-f]{2}/([^/]+)(?:/[^/]+)?$',
  );

  /// La photo d'un lien collé : sa page, sur Commons ou Wikipédia, la photo
  /// ouverte dans un article, ou l'adresse de l'image. Null si ce n'est pas un
  /// lien vers une photo ; savoir si elle existe est l'affaire de Commons.
  static CommonsFile? parse(String text) {
    var typed = text.trim();
    if (!typed.contains('://')) typed = 'https://$typed';
    final uri = Uri.tryParse(typed);
    if (uri == null) return null;
    final match = switch (uri.host) {
      'upload.wikimedia.org' ||
      'thumb.wikimedia.org' => _image.firstMatch(uri.path),
      'commons.wikimedia.org' || 'commons.m.wikimedia.org' =>
        _viewer.firstMatch(uri.fragment) ?? _page.firstMatch(uri.path),
      final host when host.endsWith('.wikipedia.org') =>
        _viewer.firstMatch(uri.fragment) ?? _page.firstMatch(uri.path),
      _ => null,
    };
    if (match == null) return null;
    try {
      return named(Uri.decodeComponent(match[1]!));
    } on ArgumentError {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Null si ce nom n'est pas celui d'une photo, ou s'il est trop long.
  static CommonsFile? named(String name) {
    final file = CommonsFile._(name.trim().replaceAll(' ', '_'));
    return file.url.length <= Correction.maxSourceLength &&
            _valid.hasMatch(file.url)
        ? file
        : null;
  }

  /// La licence telle que l'appli l'écrit, ou null si elle n'est pas acceptée.
  static String? licenseOf(String commonsName) {
    final license = commonsName == 'Public domain'
        ? 'Domaine public'
        : commonsName;
    return _license.hasMatch(license) ? license : null;
  }

  String get _encoded => Uri.encodeComponent(name).replaceAll("'", '%27');

  /// Sa page, qui dit son auteur et sa licence.
  String get url => 'https://commons.wikimedia.org/wiki/File:$_encoded';

  /// L'image, large de [width] au plus. L'adresse « Special:Redirect » de Commons serait
  /// plus simple, mais un navigateur refuse de la suivre depuis une autre page.
  String get image => imageOf(width);

  String imageOf(int width) {
    final hash = '${md5.convert(utf8.encode(name))}';
    return 'https://thumb.wikimedia.org/wikipedia/commons/thumb/'
        '${hash[0]}/${hash.substring(0, 2)}/$_encoded/${width}px-$_encoded';
  }

  @override
  bool operator ==(Object other) => other is CommonsFile && other.name == name;

  @override
  int get hashCode => name.hashCode;
}
