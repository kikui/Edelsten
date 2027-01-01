import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edelsten/core/services/daily_quota.dart';
import 'package:edelsten/core/services/network_status.dart';
import 'package:edelsten/core/services/online_connection.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;

/// Les valeurs du projet Firebase, données à la compilation
/// (`--dart-define-from-file=firebase/config.json`), jamais dans le dépôt.
const Map<String, String> _config = {
  'FIREBASE_API_KEY': String.fromEnvironment('FIREBASE_API_KEY'),
  'FIREBASE_APP_ID': String.fromEnvironment('FIREBASE_APP_ID'),
  'FIREBASE_SENDER_ID': String.fromEnvironment('FIREBASE_SENDER_ID'),
  'FIREBASE_PROJECT_ID': String.fromEnvironment('FIREBASE_PROJECT_ID'),
};
const String _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

/// Pour essayer l'appli sur les émulateurs : leur adresse, sans le port.
const String _emulators = String.fromEnvironment('FIREBASE_EMULATORS');

/// La communauté en ligne, ou null sans configuration : l'appli garde alors
/// celle d'exemple. Rien n'est contacté avant la première lecture.
OnlineConnection? onlineConnection({
  NetworkStatus? network,
  DailyQuota? quota,
  Map<String, String> config = _config,
}) {
  final missing = [
    for (final MapEntry(:key, :value) in config.entries)
      if (value.isEmpty) key,
  ];
  if (missing.length == config.length) return null;
  // Une erreur de compilation : la taire ferait passer l'exemple pour vrai.
  if (missing.isNotEmpty) {
    throw StateError('Configuration Firebase incomplète : $missing');
  }
  return OnlineConnection(
    () => _connect(config),
    network: network,
    quota: quota,
    readsExhausted: () => readsExhausted(config),
    readDirectly: (path) => readDirectly(config, path),
  );
}

/// Vrai si Firestore refuse de lire faute d'offre (429). Le SDK, lui, dit la même
/// chose que sans réseau. Coûte une lecture si l'offre n'est pas épuisée.
Future<bool> readsExhausted(
  Map<String, String> config, {
  http.Client? client,
}) async {
  try {
    final response = await _get(
      config,
      'trends/all',
      client,
    ).timeout(const Duration(seconds: 5));
    return response.statusCode == 429;
  } catch (_) {
    return false;
  }
}

/// Le document [path], que les règles laissent lire à tous, sans le SDK : une
/// seule demande. Null s'il n'existe pas ; [QuotaException] si l'offre est
/// épuisée.
Future<Map<String, dynamic>?> readDirectly(
  Map<String, String> config,
  String path, {
  http.Client? client,
}) async {
  final response = await _get(
    config,
    path,
    client,
  ).timeout(const Duration(seconds: 10));
  return switch (response.statusCode) {
    200 => _valuesOf(jsonDecode(utf8.decode(response.bodyBytes)) as Map),
    404 => null,
    429 => throw const QuotaException(),
    final status => throw http.ClientException('$status pour $path'),
  };
}

Future<http.Response> _get(
  Map<String, String> config,
  String path,
  http.Client? client,
) {
  final full =
      '/v1/projects/${config['FIREBASE_PROJECT_ID']}/databases/(default)'
      '/documents/$path';
  final key = {'key': config['FIREBASE_API_KEY']};
  final uri = _emulators.isEmpty
      ? Uri.https('firestore.googleapis.com', full, key)
      : Uri.http('$_emulators:8085', full, key);
  return client?.get(uri) ?? http.get(uri);
}

/// Les `fields` d'un document ou d'un objet, en valeurs simples.
Map<String, dynamic> _valuesOf(Map<dynamic, dynamic> holder) => {
  for (final MapEntry(:key, :value)
      in (holder['fields'] as Map? ?? const {}).entries)
    key as String: _valueOf(value as Map),
};

/// Une valeur de Firestore, écrite avec son type : `{"integerValue": "12"}`.
Object? _valueOf(Map<dynamic, dynamic> typed) => switch (typed) {
  {'integerValue': final String value} => int.parse(value),
  {'mapValue': final Map value} => _valuesOf(value),
  {'arrayValue': final Map value} => [
    for (final one in value['values'] as List? ?? const [])
      _valueOf(one as Map),
  ],
  // Texte, booléen, nombre à virgule ; une date reste un texte.
  _ => typed.values.firstOrNull,
};

Future<OnlineServices> _connect(Map<String, String> config) async {
  // Déjà là si une connexion précédente a échoué après cette étape.
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: config['FIREBASE_API_KEY']!,
        appId: config['FIREBASE_APP_ID']!,
        messagingSenderId: config['FIREBASE_SENDER_ID']!,
        projectId: config['FIREBASE_PROJECT_ID']!,
        authDomain: _authDomain.isEmpty ? null : _authDomain,
      ),
    );
    if (_emulators.isNotEmpty) {
      FirebaseFirestore.instance.useFirestoreEmulator(_emulators, 8085);
      await FirebaseAuth.instance.useAuthEmulator(_emulators, 9099);
    }
  }
  return (firestore: FirebaseFirestore.instance, auth: FirebaseAuth.instance);
}
