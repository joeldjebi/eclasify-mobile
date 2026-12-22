import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Pages déjà visitées, gardées sur le téléphone : chaque réponse GET réussie de l'API est
/// enregistrée, et réaffichée quand le réseau manque (au lieu d'un écran vide). Jamais les
/// données sensibles ([isCacheablePath]). Vidé à chaque changement de compte.
abstract class OfflineCache {
  Future<String?> read(String key);
  Future<void> write(String key, String body);
  Future<void> clear();
}

/// Chemins jamais gardés : identité (KYC), portefeuille et retraits, codes de connexion.
final _sensitive = RegExp(r'(kyc|wallet|withdrawal|/auth/otp|/auth/refresh|/auth/email|recover|deletion)');

bool isCacheablePath(String path) => !_sensitive.hasMatch(path);

/// Clé d'une requête : chemin, paramètres triés et langue des réponses.
String offlineCacheKey(String path, Map<String, dynamic> query, String language) {
  final q = (query.entries.where((e) => e.value != null).map((e) => '${e.key}=${e.value}').toList()..sort()).join('&');
  return '$language $path?$q';
}

/// FNV-1a 64 bits en hexadécimal : nom de fichier court et stable pour une clé.
String _fileName(String key) {
  var h = BigInt.parse('cbf29ce484222325', radix: 16);
  final prime = BigInt.parse('100000001b3', radix: 16);
  final mask = (BigInt.one << 64) - BigInt.one;
  for (final b in utf8.encode(key)) {
    h = ((h ^ BigInt.from(b)) * prime) & mask;
  }
  return '${h.toRadixString(16).padLeft(16, '0')}.json';
}

/// Stockage dans le dossier privé de l'app (Application Support), [maxEntries] réponses au plus :
/// les plus anciennes partent en premier.
class FileOfflineCache implements OfflineCache {
  FileOfflineCache({Future<Directory> Function()? directory, this.maxEntries = 400})
      : _directory = directory ?? (() async => Directory('${(await getApplicationSupportDirectory()).path}/pages-visitees'));

  final Future<Directory> Function() _directory;
  final int maxEntries;
  Future<Directory?>? _dir;
  int _writes = 0;

  Future<Directory?> _ready() => _dir ??= () async {
        try {
          final d = await _directory();
          await d.create(recursive: true);
          return d;
        } catch (_) {
          return null; // pas de stockage (tests sans plugin) : pas de cache
        }
      }();

  @override
  Future<String?> read(String key) async {
    final d = await _ready();
    if (d == null) return null;
    try {
      final f = File('${d.path}/${_fileName(key)}');
      if (!await f.exists()) return null;
      final saved = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      // Collision de nom improbable : la clé complète est vérifiée
      return saved['key'] == key ? saved['body'] as String : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String body) async {
    final d = await _ready();
    if (d == null) return;
    try {
      await File('${d.path}/${_fileName(key)}').writeAsString(jsonEncode({'key': key, 'body': body}), flush: false);
      if (++_writes % 25 == 0) unawaited(_prune(d));
    } catch (_) {}
  }

  Future<void> _prune(Directory d) async {
    try {
      final files = await d.list().where((e) => e is File).cast<File>().toList();
      if (files.length <= maxEntries) return;
      final dated = [for (final f in files) (f, (await f.stat()).modified)]..sort((a, b) => a.$2.compareTo(b.$2));
      for (final (f, _) in dated.take(files.length - maxEntries)) {
        await f.delete().catchError((Object _) => f);
      }
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    final d = await _ready();
    if (d == null) return;
    try {
      await for (final e in d.list()) {
        if (e is File) await e.delete().catchError((Object _) => e);
      }
    } catch (_) {}
  }
}

/// Cache en mémoire (tests).
class MemoryOfflineCache implements OfflineCache {
  final entries = <String, String>{};
  @override
  Future<String?> read(String key) async => entries[key];
  @override
  Future<void> write(String key, String body) async => entries[key] = body;
  @override
  Future<void> clear() async => entries.clear();
}

/// Erreur de réseau (pas de réponse du serveur) : on peut répondre avec la copie gardée.
bool isNetworkFailure(Object e) {
  if (e is SocketException || e is HandshakeException || e is TimeoutException) return true;
  return false;
}
