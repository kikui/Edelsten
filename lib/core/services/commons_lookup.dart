import 'dart:convert';

import 'package:edelsten/core/commons_file.dart';
import 'package:edelsten/core/text_filter.dart';
import 'package:http/http.dart' as http;

/// Une photo telle que Commons la décrit.
typedef CommonsPicture = ({CommonsFile file, String author, String license});

/// Pourquoi une photo ne peut pas être proposée, à montrer tel quel.
class PictureProblem implements Exception {
  const PictureProblem(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Demande à Commons l'auteur et la licence d'une photo. Échoue par un
/// [PictureProblem] si elle ne convient pas, par autre chose si Commons ne
/// répond pas.
typedef CommonsLookup = Future<CommonsPicture> Function(CommonsFile file);

const int _maxAuthorLength = 200;

Future<CommonsPicture> lookUpOnCommons(
  CommonsFile file, {
  http.Client? client,
}) async {
  final uri = Uri.https('commons.wikimedia.org', '/w/api.php', {
    'action': 'query',
    'format': 'json',
    'formatversion': '2',
    // Sans lui, un navigateur refuse la réponse.
    'origin': '*',
    // Une photo renommée répond sous son nouveau nom.
    'redirects': '1',
    'titles': 'File:${file.name}',
    'prop': 'imageinfo',
    'iiprop': 'url|size|extmetadata',
    'iiextmetadatafilter': 'Artist|LicenseShortName',
    'iiurlwidth': '${CommonsFile.minWidth}',
  });
  final response = await (client?.get(uri) ?? http.get(uri)).timeout(
    const Duration(seconds: 15),
  );
  if (response.statusCode != 200) {
    throw http.ClientException('Réponse ${response.statusCode}', uri);
  }
  final answer = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
  final page = ((answer['query'] as Map)['pages'] as List).single as Map;
  final info = (page['imageinfo'] as List?)?.firstOrNull as Map?;
  if (info == null) {
    throw const PictureProblem('Cette photo n’existe pas sur Commons.');
  }

  final metadata = info['extmetadata'] as Map? ?? const {};
  String read(String key) => '${(metadata[key] as Map?)?['value'] ?? ''}';
  final license = CommonsFile.licenseOf(read('LicenseShortName').trim());
  if (license == null) {
    throw const PictureProblem(
      'Sa licence ne convient pas : il faut CC0, domaine public, CC BY ou '
      'CC BY-SA.',
    );
  }
  if ((info['width'] as int) <= CommonsFile.minWidth) {
    throw const PictureProblem(
      'Photo trop petite : il faut plus de ${CommonsFile.minWidth} pixels de '
      'large.',
    );
  }
  final title = page['title'] as String;
  final found = CommonsFile.named(title.substring(title.indexOf(':') + 1));
  // L'adresse déduite du nom doit être la bonne : c'est elle que tous verront.
  if (found == null ||
      !_sameImage(found.imageOf(CommonsFile.minWidth), '${info['thumburl']}')) {
    throw const PictureProblem('Cette photo ne peut pas être reprise ici.');
  }
  final author = plainAuthor(read('Artist'));
  if (author.isEmpty) {
    throw const PictureProblem('Commons ne dit pas qui est son auteur.');
  }
  if (TextProblem.of(author) != null) {
    throw const PictureProblem('Le nom de son auteur ne peut pas être publié.');
  }
  return (file: found, author: author, license: license);
}

bool _sameImage(String expected, String given) =>
    Uri.decodeFull(Uri.parse(expected).path) ==
    Uri.decodeFull(Uri.parse(given).path);

final _hidden = RegExp(
  r'<(\w+)[^>]*display: ?none[^>]*>.*?</\1>|<style.*?</style>',
  dotAll: true,
);
final _breaks = RegExp(r'<(br|/?(div|p|li|td|tr))\b[^>]*>');
final _tags = RegExp('<[^>]*>');
final _entities = RegExp(r'&(#x[0-9a-fA-F]+|#\d+|\w+);');
const _named = {
  'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'", 'nbsp': ' ', //
};

/// Le nom d'auteur que Commons donne en HTML, sans ses adresses web ni mail :
/// le filtre les refuse partout, et le crédit renvoie à la page, qui les a.
String plainAuthor(String html) {
  final text = html
      .replaceAll(_hidden, '')
      .replaceAll(_breaks, ' ')
      .replaceAll(_tags, '')
      .replaceAllMapped(_entities, (match) => _character(match[1]!));
  final words = [
    for (final word in text.split(RegExp(r'\s+')))
      if (_withoutAddress(word) case final kept when kept.isNotEmpty) kept,
  ];
  final author = words.join(' ').replaceFirst(RegExp(r'[\s,;:–—-]+$'), '');
  if (author.toLowerCase() == 'unknown author') return 'Auteur non nommé';
  final letters = author.runes;
  return letters.length <= _maxAuthorLength
      ? author
      : '${String.fromCharCodes(letters.take(_maxAuthorLength - 1))}…';
}

/// « iRocks.com » garde « iRocks » ; une adresse entière disparaît.
String _withoutAddress(String word) => switch (TextProblem.of(word)) {
  TextProblem.link || TextProblem.email =>
    word.contains('://') || word.contains('www.')
        ? ''
        : word.split(RegExp('[.@]')).first,
  _ => word,
};

String _character(String entity) {
  if (!entity.startsWith('#')) return _named[entity] ?? ' ';
  final code = entity.startsWith('#x')
      ? int.tryParse(entity.substring(2), radix: 16)
      : int.tryParse(entity.substring(1));
  return code == null || code > 0x10ffff ? ' ' : String.fromCharCode(code);
}
