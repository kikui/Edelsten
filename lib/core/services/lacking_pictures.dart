import 'dart:async';

import 'package:edelsten/core/services/browser_pictures_stub.dart'
    if (dart.library.js_interop) 'package:edelsten/core/services/browser_pictures.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:flutter/foundation.dart';

/// Les images qui manquent, ou qu'une plus petite remplace, faute de réseau :
/// redemandées dès qu'il revient. Une image se désigne par sa source, comme
/// dans `StoneImage`.
class LackingPictures extends ChangeNotifier {
  LackingPictures(this._network, {this.delays = const []}) {
    _network.addListener(_networkChanged);
  }

  /// Écoute aussi le service worker, seul à savoir ce qu'il a remplacé.
  factory LackingPictures.ofDevice(NetworkStatus network) {
    final pictures = LackingPictures(
      network,
      delays: const [
        Duration(seconds: 10),
        Duration(seconds: 30),
        Duration(seconds: 90),
      ],
    );
    followPictures(
      onReplaced: (url) {
        final source = sourceOfUrl(url);
        if (source != null) pictures.add(source);
      },
      onKept: pictures.retry,
    );
    return pictures;
  }

  final NetworkStatus _network;

  /// Quand redemander sans signe du réseau : un Wi-Fi qui ne menait nulle part
  /// peut se remettre à marcher sans que le navigateur le dise.
  final List<Duration> delays;

  final Set<String> _lacking = {};
  final Map<String, int> _attempts = {};
  Timer? _timer;
  int _waits = 0;

  /// Change quand l'image est à redemander.
  int attemptOf(String source) => _attempts[source] ?? 0;

  void add(String source) {
    if (_lacking.add(source)) _wait();
  }

  /// Redemande tout ce qui manque ; ce qui manque encore reviendra par [add].
  void retry() {
    _timer?.cancel();
    _timer = null;
    if (_lacking.isEmpty) return;
    for (final source in _lacking) {
      _attempts[source] = attemptOf(source) + 1;
    }
    _lacking.clear();
    notifyListeners();
  }

  void _networkChanged() {
    _waits = 0;
    if (_network.offline) {
      _timer?.cancel();
      _timer = null;
    } else {
      retry();
    }
  }

  void _wait() {
    if (_timer != null || _network.offline || _waits >= delays.length) return;
    _timer = Timer(delays[_waits++], retry);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _network.removeListener(_networkChanged);
    super.dispose();
  }
}

final RegExp _published = RegExp(
  r'/assets/(assets/images/.+?)(?:\.[0-9a-f]{8})?(\.\w+)$',
);

/// La source d'une image livrée avec l'appli, d'après son adresse en ligne, où
/// `--web-content-hash` a mis l'empreinte du contenu.
String? sourceOfUrl(String url) {
  final match = _published.firstMatch(url);
  return match == null ? null : '${match[1]}${match[2]}';
}
