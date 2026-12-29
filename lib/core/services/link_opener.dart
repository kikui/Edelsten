import 'package:url_launcher/url_launcher.dart';

/// Ouvre une page dans le navigateur ; faux si c'est impossible.
typedef LinkOpener = Future<bool> Function(Uri url);

Future<bool> openInBrowser(Uri url) => launchUrl(url);
