{{flutter_js}}
{{flutter_build_config}}

// Sans `serviceWorkerSettings`, que Flutter met par défaut : son service worker, en fin de vie, prendrait la place du nôtre
// (service_worker.js).
//
// `suppressMultithreadingWarning` : le moteur de la version WebAssembly dessinerait dans un fil à part si l'hébergeur isolait la page
// (en-têtes COOP et COEP), ce qui pourrait bloquer les photos de Commons. Il le rappellerait sinon à chaque ouverture, dans la console.
_flutter.loader.load({ config: { suppressMultithreadingWarning: true } });
