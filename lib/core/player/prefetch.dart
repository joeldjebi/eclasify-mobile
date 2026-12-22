import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/catalog.dart';
import '../api/models.dart';
import '../i18n/i18n.dart';
import 'audio_language.dart';
import 'downloads.dart';
import 'hls_playback.dart';
import 'playback_options.dart';

/// Préchargement léger de l'épisode suivant d'une série : dans les 90 dernières secondes de
/// l'épisode en cours, on récupère son détail (liens et jeton, donc pas d'attente réseau à
/// l'enchaînement) et on « réchauffe » le début du flux (playlist + premier segment de 6 s, ou
/// 64 Ko du fichier) : quelques dizaines de Ko. Jamais en mode Économie, jamais si l'enchaînement
/// automatique est coupé ou si l'épisode se répète. Tout échec est silencieux.
class NextEpisodePrefetcher {
  NextEpisodePrefetcher(this._ref, {Dio? dio}) : _dio = dio ?? Dio();
  final Ref _ref;
  final Dio _dio;

  /// Délai avant la fin à partir duquel on précharge.
  static const lead = Duration(seconds: 90);

  /// Octets lus au plus pour réchauffer le début d'un flux.
  static const warmBytes = 128 * 1024;

  String? _startedFor;
  final _details = <String, (Teaching, DateTime)>{};

  /// Durée de validité d'un détail préchargé (ses liens de lecture valent 6 h côté serveur).
  static const detailTtl = Duration(minutes: 30);

  /// Messages préparés récemment (pas deux fois en [detailTtl]).
  final _warmedAt = <String, DateTime>{};

  /// Détail déjà chargé de l'épisode [id] (à usage unique), ou null.
  Teaching? take(String id) {
    final hit = _details.remove(id);
    if (hit == null || DateTime.now().difference(hit.$2) > detailTtl) return null;
    return hit.$1;
  }

  /// Prépare la lecture des messages que le fidèle va probablement lancer (rangée « Reprendre ») :
  /// leur détail (liens de lecture) est chargé à l'avance, et le début du flux du premier est
  /// « réchauffé » (playlist + premier segment : quelques dizaines de Ko). Au toucher, plus
  /// d'attente de l'API. Jamais en mode Économie ; 1 message sur réseau mobile, 3 en Wi-Fi ;
  /// rien pour un message téléchargé. Tout échec est silencieux.
  Future<void> warmLikely(List<String> ids) async {
    final options = _ref.read(playbackOptionsProvider);
    if (options.dataMode == DataMode.saver) return;
    final network = _ref.read(networkKindProvider);
    // Réseau connu seulement (Wi-Fi ou mobile) : hors connexion ou pas encore lu, rien
    if (network != NetworkKind.wifi && network != NetworkKind.mobile) return;
    final limit = network == NetworkKind.mobile ? 1 : 3;
    final downloads = _ref.read(downloadsProvider);
    final now = DateTime.now();
    final todo = [
      for (final id in ids.take(limit))
        if (!downloads.containsKey(id) && now.difference(_warmedAt[id] ?? DateTime(0)) > detailTtl) id,
    ];
    for (final (i, id) in todo.indexed) {
      _warmedAt[id] = now;
      try {
        final full = await _ref.read(catalogProvider).teaching(id);
        _details[id] = (full, DateTime.now());
        if (i > 0 || ids.first != id) continue; // flux réchauffé pour le premier seulement
        final sources = await resolvePlaybackSources(
          full,
          video: full.isVideo,
          mode: options.dataMode,
          network: network,
          audioLanguage: _ref.read(audioLanguageChoiceProvider) ?? _ref.read(appLanguageProvider),
        );
        if (sources.isNotEmpty) await _warm(sources.first);
      } catch (_) {
        _warmedAt.remove(id); // nouvel essai à la prochaine occasion
      }
    }
  }

  /// À appeler régulièrement pendant la lecture de [t] (position, durée).
  Future<void> maybe(Teaching t, Duration position, Duration duration) async {
    if (_startedFor == t.id || t.series == null || duration <= Duration.zero) {
      return;
    }
    final left = duration - position;
    if (left > lead || left < Duration.zero) return;
    final options = _ref.read(playbackOptionsProvider);
    if (options.dataMode == DataMode.saver ||
        !options.autoplayNext ||
        options.repeatOne) {
      return;
    }
    _startedFor = t.id;
    try {
      final series = await _ref.read(seriesProvider(t.series!.id).future);
      final next = neighborInSeries(series.teachings, t.id, 1);
      if (next == null) return;
      final full = next.hasPlaybackLinks
          ? next
          : await _ref.read(catalogProvider).teaching(next.id);
      _details[next.id] = (full, DateTime.now());
      final network = _ref.read(networkKindProvider);
      final sources = await resolvePlaybackSources(
        full,
        video: full.isVideo,
        mode: options.dataMode,
        network: network,
        audioLanguage: _ref.read(audioLanguageChoiceProvider) ?? _ref.read(appLanguageProvider),
      );
      if (sources.isNotEmpty) await _warm(sources.first);
    } catch (_) {
      // Préchargement : jamais d'erreur visible
    }
  }

  Future<void> _warm(PlaybackSource source) async {
    final opts = Options(
      headers: {'Range': 'bytes=0-${warmBytes - 1}'},
      responseType: ResponseType.plain,
      receiveTimeout: const Duration(seconds: 6),
      validateStatus: (s) => s != null && s < 400,
    );
    if (!source.hls) {
      await _dio.getUri<String>(
        source.uri,
        options: Options(
          headers: opts.headers,
          responseType: ResponseType.bytes,
          receiveTimeout: opts.receiveTimeout,
          validateStatus: opts.validateStatus,
        ),
      );
      return;
    }
    var playlist = Uri.parse(source.uri.toString());
    var text =
        (await _dio.getUri<String>(
          playlist,
          options: Options(
            responseType: ResponseType.plain,
            receiveTimeout: opts.receiveTimeout,
          ),
        )).data ??
        '';
    // Master : on réchauffe la variante la plus légère (celle par laquelle le lecteur démarre)
    final variants = parseMasterPlaylist(text, playlist);
    if (variants.isNotEmpty) {
      final lightest = ([
        ...variants,
      ]..sort((a, b) => a.bandwidth.compareTo(b.bandwidth))).first;
      playlist = lightest.uri;
      text =
          (await _dio.getUri<String>(
            playlist,
            options: Options(
              responseType: ResponseType.plain,
              receiveTimeout: opts.receiveTimeout,
            ),
          )).data ??
          '';
    }
    final first = text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .firstWhere(
          (l) => l.isNotEmpty && !l.startsWith('#'),
          orElse: () => '',
        );
    if (first.isEmpty) return;
    await _dio.getUri<List<int>>(
      playlist.resolve(first),
      options: Options(
        headers: opts.headers,
        responseType: ResponseType.bytes,
        receiveTimeout: opts.receiveTimeout,
        validateStatus: opts.validateStatus,
      ),
    );
  }
}

final nextEpisodePrefetcherProvider = Provider<NextEpisodePrefetcher>(
  (ref) => NextEpisodePrefetcher(ref),
);
