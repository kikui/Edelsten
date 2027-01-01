import 'dart:js_interop';

import 'package:web/web.dart';

extension on Navigator {
  /// Absent d'une page sans https et de certaines navigations privées.
  @JS('serviceWorker')
  external ServiceWorkerContainer? get workers;
}

/// Ce que dit `web/service_worker.js` d'une image.
extension type _PictureNews(JSObject _) implements JSObject {
  external String? get type;
  external String? get url;
}

/// [onReplaced] : une image donnée à la place de celle de cette adresse.
/// [onKept] : une image vient d'arriver du réseau et d'être gardée.
void followPictures({
  required void Function(String url) onReplaced,
  required void Function() onKept,
}) {
  void tell(MessageEvent event) {
    final data = event.data;
    if (!data.isA<JSObject>()) return;
    final news = _PictureNews(data as JSObject);
    final url = news.url;
    if (news.type == 'image-remplacee' && url != null) onReplaced(url);
    if (news.type == 'image-gardee') onKept();
  }

  window.navigator.workers?.addEventListener('message', tell.toJS);
}
