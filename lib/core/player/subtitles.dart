import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../api/models.dart';
import '../i18n/i18n.dart';
import '../storage/local_store.dart';
import 'audio_language.dart';
import 'downloads.dart';
import 'player_controller.dart';

// Sous-titres automatiques (VTT servis par l'API : `Teaching.subtitles`). Affichés par nos soins
// (vidéo : ligne sur l'image ; audio : transcription) à partir de la position de lecture, sans
// toucher au lecteur natif : rien ne change pour le HLS, le PiP ni la lecture en arrière-plan.

/// Une ligne de sous-titre.
class SubtitleCue {
  const SubtitleCue(this.start, this.end, this.text);
  final Duration start;
  final Duration end;
  final String text;
}

Duration? _timestamp(String raw) {
  final m = RegExp(r'^(?:(\d+):)?(\d{1,2}):(\d{2})(?:[.,](\d{1,3}))?$').firstMatch(raw.trim());
  if (m == null) return null;
  final ms = int.parse((m.group(4) ?? '0').padRight(3, '0'));
  return Duration(hours: int.tryParse(m.group(1) ?? '') ?? 0, minutes: int.parse(m.group(2)!), seconds: int.parse(m.group(3)!), milliseconds: ms);
}

String _clean(String s) => s
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&amp;', '&')
    .trim();

/// Lit un fichier WebVTT : ignore l'en-tête, NOTE / STYLE / REGION, les identifiants de bloc, les
/// réglages de position et les balises ; les lignes vides ou à l'envers sont écartées.
List<SubtitleCue> parseWebVtt(String source) {
  final blocks = source.replaceAll('\r\n', '\n').replaceAll('\r', '\n').replaceFirst('﻿', '').split(RegExp(r'\n{2,}'));
  final cues = <SubtitleCue>[];
  for (final block in blocks) {
    final lines = block.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) continue;
    final first = lines.first.trim();
    if (first.startsWith('WEBVTT') || first.startsWith('NOTE') || first.startsWith('STYLE') || first.startsWith('REGION')) {
      // L'en-tête peut être collé au premier bloc (pas de ligne vide) : on cherche tout de même un horodatage
      if (!lines.any((l) => l.contains('-->'))) continue;
    }
    final at = lines.indexWhere((l) => l.contains('-->'));
    if (at < 0) continue;
    final parts = lines[at].split('-->');
    final start = _timestamp(parts[0]);
    final end = _timestamp(parts[1].trim().split(RegExp(r'\s+')).first);
    if (start == null || end == null || end <= start) continue;
    final text = _clean(lines.sublist(at + 1).join('\n'));
    if (text.isNotEmpty) cues.add(SubtitleCue(start, end, text));
  }
  cues.sort((a, b) => a.start.compareTo(b.start));
  return cues;
}

/// Ligne affichée à [position] (début inclus, fin exclue) ; -1 entre deux lignes.
int activeCueIndex(List<SubtitleCue> cues, Duration position) {
  var lo = 0, hi = cues.length - 1, found = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (cues[mid].start <= position) {
      found = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return found >= 0 && position < cues[found].end ? found : -1;
}

/// Dernière ligne commencée à [position] (elle reste affichée dans la transcription pendant les
/// silences) ; -1 avant la première.
int currentCueIndex(List<SubtitleCue> cues, Duration position) {
  var lo = 0, hi = cues.length - 1, found = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (cues[mid].start <= position) {
      found = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return found;
}

/// Langue des sous-titres à afficher (null : désactivés).
/// - choix mémorisé « off » : désactivés ; une langue disponible : celle-ci ;
/// - sans choix : la langue de l'app si le message est dans une autre langue et que la piste existe.
String? resolveSubtitleLanguage({required String? choice, required String? teachingLanguage, required String appLanguage, required List<SubtitleTrack> tracks}) {
  bool has(String l) => tracks.any((t) => t.language == l && t.url.isNotEmpty);
  if (tracks.isEmpty) return null;
  if (choice == 'off') return null;
  if (choice != null && has(choice)) return choice;
  final lang = teachingLanguage?.toLowerCase();
  if (lang != null && lang.isNotEmpty && lang != appLanguage && has(appLanguage)) return appLanguage;
  return null;
}

/// Langue de la transcription (audio) : celle des sous-titres, à défaut la langue de l'app, puis la première piste.
String? transcriptLanguage({required String? resolved, required String appLanguage, required List<SubtitleTrack> tracks}) {
  if (resolved != null) return resolved;
  if (tracks.isEmpty) return null;
  return tracks.any((t) => t.language == appLanguage) ? appLanguage : tracks.first.language;
}

/// Choix mémorisé du fidèle : `off`, `fr`, `en`… ; null tant qu'il n'a rien choisi.
class SubtitleChoiceNotifier extends Notifier<String?> {
  static const key = 'subtitles.choice';

  @override
  String? build() {
    try {
      return ref.read(prefsProvider).getString(key);
    } catch (_) {
      return null;
    }
  }

  void set(String choice) {
    state = choice;
    try {
      ref.read(prefsProvider).setString(key, choice);
    } catch (_) {}
  }
}

final subtitleChoiceProvider = NotifierProvider<SubtitleChoiceNotifier, String?>(SubtitleChoiceNotifier.new);

/// Langue à afficher pour [t] selon le choix mémorisé et la langue de l'app (à appeler dans un `build`).
/// Le défaut compare avec la langue du SON joué (version doublée comprise), pas celle du message.
/// [offlineFile] : le son joué est le fichier téléchargé (lecteur audio), dans sa propre langue.
String? subtitleLanguageFor(WidgetRef ref, Teaching t, {bool offlineFile = false}) {
  final loaded = offlineFile ? ref.watch(playerProvider.select((n) => n.teaching?.id == t.id ? n.audioLanguage : null)) : null;
  final local = offlineFile && loaded == null ? ref.watch(downloadsProvider)[t.id] : null;
  final audio = loaded ?? local?.language ?? playedAudioLanguage(t, ref.watch(audioLanguageProvider));
  return resolveSubtitleLanguage(
    choice: ref.watch(subtitleChoiceProvider),
    teachingLanguage: audio,
    appLanguage: ref.watch(appLanguageProvider),
    tracks: t.subtitles,
  );
}

/// Fichier des sous-titres rangé à côté d'un téléchargement (`<id>.m4a` → `<id>.fr.vtt`).
String subtitlePathFor(String mediaPath, String language) {
  final dot = mediaPath.lastIndexOf('.');
  return '${dot > mediaPath.lastIndexOf('/') ? mediaPath.substring(0, dot) : mediaPath}.$language.vtt';
}

/// Adresse complète d'une piste (l'API donne un chemin relatif à son hôte).
String subtitleUrl(String url) => Uri.parse(apiBaseUrl).resolve(url).toString();

/// Chargeur de VTT (remplaçable dans les tests).
final subtitleFetcherProvider = Provider<Future<String> Function(String url)>((_) => (url) async {
      final res = await Dio().get<String>(url, options: Options(responseType: ResponseType.plain, receiveTimeout: const Duration(seconds: 15)));
      return res.data ?? '';
    });

class SubtitleRequest {
  const SubtitleRequest(this.teachingId, this.language, this.url);
  final String teachingId;
  final String language;
  final String url;

  @override
  bool operator ==(Object other) => other is SubtitleRequest && other.teachingId == teachingId && other.language == language && other.url == url;
  @override
  int get hashCode => Object.hash(teachingId, language, url);
}

/// Lignes d'une piste : lues sur le téléphone si le message est téléchargé avec cette langue
/// (marche sans réseau), sinon chargées depuis l'API, et seulement quand on les affiche.
final subtitleCuesProvider = FutureProvider.autoDispose.family<List<SubtitleCue>, SubtitleRequest>((ref, req) async {
  final local = ref.read(downloadsProvider)[req.teachingId];
  if (local != null) {
    try {
      final f = File(subtitlePathFor(local.path, req.language));
      if (await f.exists()) return parseWebVtt(await f.readAsString());
    } catch (_) {
      // Fichier illisible : on tente le réseau
    }
  }
  return parseWebVtt(await ref.read(subtitleFetcherProvider)(subtitleUrl(req.url)));
});

/// Télécharge la piste de la langue de l'app à côté du fichier hors ligne (petite ; sans échec bloquant).
Future<void> downloadSubtitlesFor(Teaching t, String mediaPath, String appLanguage, {Future<void> Function(String url, String path)? fetch}) async {
  final track = t.subtitleIn(appLanguage);
  if (track == null) return;
  try {
    final path = subtitlePathFor(mediaPath, appLanguage);
    final url = subtitleUrl(track.url);
    if (fetch != null) {
      await fetch(url, path);
    } else {
      await Dio().download(url, path);
    }
  } catch (_) {
    // Les sous-titres sont un plus : le message reste téléchargé sans eux
  }
}

/// Supprime les sous-titres rangés à côté d'un téléchargement.
Future<void> deleteSubtitleFiles(String mediaPath) async {
  for (final lang in const ['fr', 'en']) {
    try {
      final f = File(subtitlePathFor(mediaPath, lang));
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}

/// Téléchargement d'un fichier de sous-titres (null : Dio) ; remplaçable dans les tests.
final subtitleDownloaderProvider = Provider<Future<void> Function(String url, String path)?>((_) => null);
