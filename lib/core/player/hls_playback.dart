import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import 'audio_language.dart';

// Lecture HLS adaptatif (contrat : eclasify-back/docs/playback-hls.md) : choix de la source,
// plafonnement du débit selon le mode « Économie de data », repli sur les fichiers historiques.
//
// Plafonnement : video_player n'expose ni `maxVideoSize` ni `preferredPeakBitRate`, et celui de
// just_audio n'existe que sur iOS. Pour que la même règle vaille sur iOS et Android, on choisit
// directement la playlist de VARIANTE (`…/{id}.m3u8`) au lieu du master quand un plafond s'applique.
// Le jeton de l'API suit dans l'URL (URI relatives), aucun en-tête n'est nécessaire.

/// Réglage « Économie de data » du Profil.
enum DataMode { auto, saver, max }

/// Réseau actuel (distinguer Wi-Fi et données mobiles).
enum NetworkKind { unknown, wifi, mobile, offline }

/// Dernier réseau connu, lu de façon synchrone au lancement d'une lecture (aucun aller-retour natif
/// avant le démarrage). Rafraîchi sans attente à chaque lancement de lecture et au retour dans l'app :
/// un changement Wi-Fi / données mobiles est donc pris en compte au plus tard à la lecture suivante.
/// `unknown` tant que la première lecture n'a pas répondu (le mode Auto ne plafonne alors rien).
/// Remplaçable dans les tests.
class NetworkKindNotifier extends Notifier<NetworkKind> {
  @override
  NetworkKind build() {
    unawaited(refresh());
    return NetworkKind.unknown;
  }

  Future<void> refresh() async {
    try {
      final kind = networkKindOf(await Connectivity().checkConnectivity());
      if (ref.mounted) state = kind;
    } catch (_) {
      // Pas de plugin (tests) ou réseau illisible : on garde la dernière valeur
    }
  }
}

final networkKindProvider = NotifierProvider<NetworkKindNotifier, NetworkKind>(NetworkKindNotifier.new);

NetworkKind networkKindOf(List<ConnectivityResult> r) {
  if (r.contains(ConnectivityResult.wifi) ||
      r.contains(ConnectivityResult.ethernet)) {
    return NetworkKind.wifi;
  }
  if (r.contains(ConnectivityResult.mobile)) return NetworkKind.mobile;
  if (r.isNotEmpty && r.every((e) => e == ConnectivityResult.none)) {
    return NetworkKind.offline;
  }
  return NetworkKind.unknown;
}

/// Quelle variante audio lire.
enum AudioPick {
  /// Master : le lecteur choisit (audio `light` ou `standard`).
  adaptive,

  /// La plus légère (`light`, 48 kbit/s).
  lightest,

  /// La plus lourde (`standard`, 64 kbit/s).
  best,
}

/// Plafond de lecture décidé par le mode et le réseau.
class PlaybackCap {
  const PlaybackCap({this.audio = AudioPick.adaptive, this.maxVideoHeight});
  final AudioPick audio;

  /// Hauteur vidéo maximale (240, 360…) ; null : master complet (adaptatif, jusqu'à 720p).
  final int? maxVideoHeight;

  @override
  bool operator ==(Object other) =>
      other is PlaybackCap &&
      other.audio == audio &&
      other.maxVideoHeight == maxVideoHeight;
  @override
  int get hashCode => Object.hash(audio, maxVideoHeight);
  @override
  String toString() => 'PlaybackCap($audio, $maxVideoHeight)';
}

/// Hauteur vidéo maximale du mode Économie, et en Auto sur données mobiles.
const saverVideoHeight = 240;
const autoMobileVideoHeight = 360;

/// Règle de plafonnement.
/// - Économie : audio `light`, vidéo 240p, quel que soit le réseau.
/// - Auto : adaptatif (master) en Wi-Fi ou réseau inconnu ; sur données mobiles audio `light`, vidéo ≤ 360p.
/// - Qualité max : audio `standard`, vidéo en master complet (jusqu'à 720p, le lecteur adapte).
PlaybackCap capFor(DataMode mode, NetworkKind network) => switch (mode) {
  DataMode.saver => const PlaybackCap(
    audio: AudioPick.lightest,
    maxVideoHeight: saverVideoHeight,
  ),
  DataMode.max => const PlaybackCap(audio: AudioPick.best),
  DataMode.auto =>
    network == NetworkKind.mobile
        ? const PlaybackCap(
            audio: AudioPick.lightest,
            maxVideoHeight: autoMobileVideoHeight,
          )
        : const PlaybackCap(),
};

/// Variante d'un master HLS.
class HlsVariant {
  const HlsVariant({required this.uri, required this.bandwidth, this.height});
  final Uri uri;
  final int bandwidth;

  /// Hauteur de l'image (RESOLUTION) ; null pour l'audio seul.
  final int? height;

  @override
  String toString() => 'HlsVariant($uri, $bandwidth, $height)';
}

/// Variantes lues dans un master playlist (`#EXT-X-STREAM-INF`), URI résolues par rapport au master.
List<HlsVariant> parseMasterPlaylist(String text, Uri master) {
  final out = <HlsVariant>[];
  Map<String, String>? pending;
  for (final raw in text.split(RegExp(r'\r?\n'))) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#EXT-X-STREAM-INF:')) {
      pending = {
        for (final m in RegExp(
          r'([A-Z0-9-]+)=("[^"]*"|[^,]*)',
        ).allMatches(line.substring(18)))
          m.group(1)!: m.group(2)!.replaceAll('"', ''),
      };
    } else if (!line.startsWith('#') && pending != null) {
      final bandwidth =
          int.tryParse(pending['AVERAGE-BANDWIDTH'] ?? '') ??
          int.tryParse(pending['BANDWIDTH'] ?? '');
      final res = pending['RESOLUTION']?.split('x');
      out.add(
        HlsVariant(
          uri: master.resolve(line),
          bandwidth: bandwidth ?? 0,
          height: res != null && res.length == 2 ? int.tryParse(res[1]) : null,
        ),
      );
      pending = null;
    }
  }
  return out;
}

/// Variantes d'après `hlsQualities` de l'API (aucune requête réseau) : `…/master.m3u8` → `…/{id}.m3u8`.
/// Vide si le master n'a pas la forme du contrat.
List<HlsVariant> variantsFromQualities(
  Uri master,
  List<HlsQuality> qualities, {
  required bool audio,
}) {
  if (!master.path.endsWith('/master.m3u8')) return const [];
  return [
    for (final q in qualities)
      if (q.isAudio == audio)
        HlsVariant(
          uri: master.resolve('${q.id}.m3u8'),
          bandwidth: q.peakBitrate ?? q.bitrate ?? 0,
          height: q.height,
        ),
  ];
}

/// Variante audio demandée (null : laisser le master).
HlsVariant? pickAudioVariant(List<HlsVariant> variants, AudioPick pick) {
  if (variants.isEmpty || pick == AudioPick.adaptive) return null;
  final sorted = [...variants]
    ..sort((a, b) => a.bandwidth.compareTo(b.bandwidth));
  return pick == AudioPick.lightest ? sorted.first : sorted.last;
}

/// Plus haute variante vidéo dont la hauteur ne dépasse pas [maxHeight] ; à défaut, la plus légère.
HlsVariant? pickVideoVariant(List<HlsVariant> variants, int maxHeight) {
  if (variants.isEmpty) return null;
  final sorted = [...variants]
    ..sort((a, b) => a.bandwidth.compareTo(b.bandwidth));
  final fitting = sorted.where((v) => (v.height ?? 0) <= maxHeight).toList();
  return fitting.isEmpty ? sorted.first : fitting.last;
}

/// Une source à essayer, dans l'ordre : HLS d'abord, fichier historique ensuite.
class PlaybackSource {
  const PlaybackSource(this.uri, {required this.hls, required this.label});
  final Uri uri;
  final bool hls;

  /// Pour les journaux et les tests : `hls-master`, `hls-variant`, `file`.
  final String label;

  @override
  String toString() => 'PlaybackSource($label, $uri)';
}

typedef MasterFetcher = Future<String> Function(Uri master);

Future<String> fetchMasterPlaylist(Uri master) async {
  final res = await Dio().getUri<String>(
    master,
    options: Options(
      responseType: ResponseType.plain,
      receiveTimeout: const Duration(seconds: 6),
      sendTimeout: const Duration(seconds: 6),
    ),
  );
  return res.data ?? '';
}

/// Sources de lecture d'un enseignement, par ordre de préférence.
/// [video] : lecteur vidéo (image + son) ; sinon lecteur audio (pour une vidéo : l'audio seul).
/// 1. HLS (master, ou variante plafonnée selon [mode] et [network]) ; 2. `videoUrl` / `streamUrl` historiques.
/// HLS absent : seulement les fichiers historiques. Variante introuvable en mode plafonné (master illisible) :
/// on évite le master, qui coûterait plus que demandé, et on passe aux fichiers historiques.
Future<List<PlaybackSource>> resolvePlaybackSources(
  Teaching t, {
  required bool video,
  required DataMode mode,
  required NetworkKind network,
  MasterFetcher? fetchMaster,
  String? audioLanguage,
}) async {
  // Version doublée dans la langue audio préférée : son propre master, sans repli sur les fichiers
  // historiques (ils sont dans la langue de l'original)
  final track = audioLanguage == null ? null : resolveAudioTrack(t, audioLanguage);
  final dubbed = track != null && track.dubbed;
  final masterUrl = dubbed
      ? (video ? track.hlsUrl : (t.isVideo ? track.audioHlsUrl : track.hlsUrl))
      : (video ? t.hlsUrl : (t.isVideo ? t.audioHlsUrl : t.hlsUrl));
  final fileUrl = dubbed ? null : (video ? t.videoUrl : t.streamUrl);
  final out = <PlaybackSource>[];
  if (masterUrl != null) {
    final master = Uri.parse(masterUrl);
    final cap = capFor(mode, network);
    // Audio : deux qualités seulement (48 et 64 kbit/s), l'adaptatif n'apporte rien ; on va droit à
    // la variante (un échange réseau de moins au démarrage)
    final audioPick = cap.audio == AudioPick.adaptive ? AudioPick.best : cap.audio;
    final adaptiveAudio = !video && cap.audio == AudioPick.adaptive;
    final wantsVariant = video ? cap.maxVideoHeight != null : true;
    if (!wantsVariant) {
      out.add(PlaybackSource(master, hls: true, label: 'hls-master'));
    } else {
      var variants = variantsFromQualities(
        master,
        t.hlsQualities ?? const [],
        audio: !video,
      );
      // Audio adaptatif sans liste de qualités dans le détail : le master, sans requête de plus
      if (variants.isEmpty && adaptiveAudio) {
        out.add(PlaybackSource(master, hls: true, label: 'hls-master'));
      } else if (variants.isEmpty) {
        try {
          variants = parseMasterPlaylist(
            await (fetchMaster ?? fetchMasterPlaylist)(master),
            master,
          );
        } catch (_) {
          variants = const [];
        }
      }
      final v = video
          ? pickVideoVariant(variants, cap.maxVideoHeight!)
          : pickAudioVariant(variants, audioPick);
      if (v != null) {
        out.add(PlaybackSource(v.uri, hls: true, label: 'hls-variant'));
        // Secours : le m4a s'il existe (une autre playlist échouerait pour la même raison) ;
        // sinon (doublage) le master
        if (adaptiveAudio && fileUrl == null) out.add(PlaybackSource(master, hls: true, label: 'hls-master'));
      }
    }
  }
  if (fileUrl != null) {
    out.add(PlaybackSource(Uri.parse(fileUrl), hls: false, label: 'file'));
  }
  return out;
}

/// Essaie les sources dans l'ordre : la première qui se charge gagne, sans rien signaler au fidèle
/// tant qu'une suivante existe. La dernière erreur est relancée si toutes échouent.
Future<T> loadWithFallback<T>(
  List<PlaybackSource> sources,
  Future<T> Function(PlaybackSource source) load, {
  bool Function()? cancelled,
  void Function(PlaybackSource source, Object error)? onFailure,
}) async {
  Object? last;
  for (final s in sources) {
    if (cancelled?.call() ?? false) break;
    try {
      return await load(s);
    } catch (e) {
      last = e;
      onFailure?.call(s, e);
    }
  }
  throw last ?? StateError('Aucune source de lecture.');
}

/// Fichier à télécharger pour le hors-ligne : (lien, poids connu en octets ou null).
/// La bibliothèque hors ligne se lit en audio : une vidéo garde son audio `streamUrl` (≈ 64 kbit/s)
/// plutôt que le MP4 360p de `downloadUrl` (~10 fois plus lourd) ; `downloadUrl` sert dès que
/// c'est l'audio léger (enseignement audio) ou la seule piste disponible.
({String url, int? size, String ext})? downloadSourceFor(Teaching t) {
  if (t.downloadUrl != null && !(t.isVideo && t.streamUrl != null)) {
    final ext = Uri.parse(t.downloadUrl!).path.toLowerCase().endsWith('.mp4')
        ? 'mp4'
        : 'm4a';
    return (url: t.downloadUrl!, size: t.downloadSize, ext: ext);
  }
  if (t.streamUrl != null) return (url: t.streamUrl!, size: null, ext: 'm4a');
  return null;
}
