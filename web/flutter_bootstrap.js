{{flutter_js}}
{{flutter_build_config}}

// Sans `serviceWorkerSettings`, que Flutter met par défaut : son service worker, en fin de vie, prendrait la place du nôtre
// (service_worker.js).
_flutter.loader.load();
