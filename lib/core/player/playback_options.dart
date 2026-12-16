import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';
import '../storage/local_store.dart';
import '../i18n/i18n.dart';
import 'hls_playback.dart';

/// Réglages de lecture mémorisés sur le téléphone (audio et vidéo).
class PlaybackOptions {
  const PlaybackOptions({
    this.speed = 1.0,
    this.skipBack = 15,
    this.skipForward = 15,
    this.autoplayNext = true,
    this.repeatOne = false,
    this.dataMode = DataMode.auto,
    this.videoAudioOnMobile = false,
  });

  /// Vitesse de lecture, de 0,5× à 2×.
  final double speed;

  /// Durée des sauts, en secondes (10, 15 ou 30).
  final int skipBack;
  final int skipForward;

  /// Enchaîner l'épisode suivant d'une série.
  final bool autoplayNext;

  /// Répéter l'épisode en cours.
  final bool repeatOne;

  /// Économie de data : Auto, Économie ou Qualité max.
  final DataMode dataMode;

  /// Les vidéos démarrent en « audio seul » quand le téléphone est sur données mobiles.
  final bool videoAudioOnMobile;

  PlaybackOptions copyWith(
          {double? speed, int? skipBack, int? skipForward, bool? autoplayNext, bool? repeatOne, DataMode? dataMode, bool? videoAudioOnMobile}) =>
      PlaybackOptions(
        speed: speed ?? this.speed,
        skipBack: skipBack ?? this.skipBack,
        skipForward: skipForward ?? this.skipForward,
        autoplayNext: autoplayNext ?? this.autoplayNext,
        repeatOne: repeatOne ?? this.repeatOne,
        dataMode: dataMode ?? this.dataMode,
        videoAudioOnMobile: videoAudioOnMobile ?? this.videoAudioOnMobile,
      );

  Map<String, dynamic> toJson() => {
        'speed': speed,
        'skipBack': skipBack,
        'skipForward': skipForward,
        'autoplayNext': autoplayNext,
        'repeatOne': repeatOne,
        'dataMode': dataMode.name,
        'videoAudioOnMobile': videoAudioOnMobile,
      };

  /// Lecture tolérante : une valeur absente ou hors limites reprend sa valeur par défaut.
  factory PlaybackOptions.fromJson(Map<String, dynamic> j) {
    const d = PlaybackOptions();
    final speed = (j['speed'] as num?)?.toDouble();
    final back = j['skipBack'] as int?;
    final forward = j['skipForward'] as int?;
    return PlaybackOptions(
      speed: speed == null ? d.speed : PlaybackSpeed.clamp(speed),
      skipBack: skipChoices.contains(back) ? back! : d.skipBack,
      skipForward: skipChoices.contains(forward) ? forward! : d.skipForward,
      autoplayNext: j['autoplayNext'] as bool? ?? d.autoplayNext,
      repeatOne: j['repeatOne'] as bool? ?? d.repeatOne,
      dataMode: DataMode.values.asNameMap()[j['dataMode']] ?? d.dataMode,
      videoAudioOnMobile: j['videoAudioOnMobile'] as bool? ?? d.videoAudioOnMobile,
    );
  }
}

/// Durées de saut proposées (secondes) : les icônes iOS existent pour chacune.
const skipChoices = [10, 15, 30];

/// Vitesses de lecture : de 0,5× à 2×, par pas de 0,05 (les boutons − / + avancent de 0,1).
abstract final class PlaybackSpeed {
  static const min = 0.5;
  static const max = 2.0;
  static const step = 0.1;

  /// Raccourcis proposés dans la feuille de vitesse.
  static const presets = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  /// Borne et arrondit au 0,05 le plus proche (évite 1.2000000000000002).
  static double clamp(double v) {
    final rounded = (v * 20).round() / 20;
    return rounded < min ? min : (rounded > max ? max : rounded);
  }

  /// Vitesse suivante (+1) ou précédente (−1) sur la grille de 0,1 : 1,25 → 1,3 ou 1,2.
  static double stepFrom(double current, int direction) {
    final tenths = current * 10;
    final next = direction > 0
        ? (tenths + 1e-6).floor() + 1
        : (tenths - 1e-6).ceil() - 1;
    return clamp(next / 10);
  }

  /// « 1× », « 1,25× », « 0,5× » (en anglais : « 1.25× »).
  static String label(double s) {
    final v = clamp(s);
    var text = v.toStringAsFixed(2);
    text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return '${AppLanguage.current == 'en' ? text : text.replaceAll('.', ',')}×';
  }
}

class PlaybackOptionsNotifier extends Notifier<PlaybackOptions> {
  static const _key = 'eclesify.playback';

  @override
  PlaybackOptions build() {
    final raw = ref.read(prefsProvider).getString(_key);
    if (raw == null) return const PlaybackOptions();
    try {
      return PlaybackOptions.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const PlaybackOptions();
    }
  }

  void _set(PlaybackOptions o) {
    state = o;
    ref.read(prefsProvider).setString(_key, jsonEncode(o.toJson()));
  }

  void setSpeed(double s) => _set(state.copyWith(speed: PlaybackSpeed.clamp(s)));
  void setSkipBack(int s) => _set(state.copyWith(skipBack: s));
  void setSkipForward(int s) => _set(state.copyWith(skipForward: s));
  void setAutoplayNext(bool on) => _set(state.copyWith(autoplayNext: on));
  void setRepeatOne(bool on) => _set(state.copyWith(repeatOne: on));
  void setDataMode(DataMode m) => _set(state.copyWith(dataMode: m));
  void setVideoAudioOnMobile(bool on) => _set(state.copyWith(videoAudioOnMobile: on));
}

final playbackOptionsProvider =
    NotifierProvider<PlaybackOptionsNotifier, PlaybackOptions>(PlaybackOptionsNotifier.new);

/// Épisode voisin dans une série ordonnée (offset +1 : suivant, −1 : précédent), ou null.
Teaching? neighborInSeries(List<Teaching> episodes, String currentId, int offset) {
  final i = episodes.indexWhere((t) => t.id == currentId);
  if (i < 0) return null;
  final j = i + offset;
  return j >= 0 && j < episodes.length ? episodes[j] : null;
}

/// Position après un saut, bornée entre 0 et la durée (durée inconnue : pas de borne haute).
Duration skipTarget(Duration position, Duration delta, Duration duration) {
  final t = position + delta;
  if (t < Duration.zero) return Duration.zero;
  if (duration > Duration.zero && t > duration) return duration;
  return t;
}

/// Lien profond de partage d'un message.
String shareLinkFor(String teachingId) => 'eclesify://app/t/$teachingId';

/// Texte de partage : titre, prédicateur, ministère et lien.
String shareTextFor(Teaching t) {
  final by = [t.preacher.fullName, t.org.name].where((s) => s.isNotEmpty).join(' · ');
  final l10n = AppLanguage.l10n;
  return '${by.isEmpty ? l10n.playbackShareText(t.title) : l10n.playbackShareTextBy(t.title, by)}\n${shareLinkFor(t.id)}';
}
