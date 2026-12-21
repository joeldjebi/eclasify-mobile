import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/player/audio_language.dart';
import '../../core/player/downloads.dart';
import '../../core/player/hls_playback.dart';
import '../../core/player/player_controller.dart';
import '../../ui/banner.dart';
import '../../ui/tokens.dart';

/// Versions audio proposées dans le menu : celles du message ; à défaut (message ouvert depuis la
/// bibliothèque hors ligne) celles notées avec le téléchargement. Moins de deux : pas de menu.
List<AudioTrack> audioTracksFor(WidgetRef ref, Teaching t) {
  if (t.audioTracks.length >= 2) return t.audioTracks;
  final local = ref.read(downloadsProvider)[t.id];
  return local != null && local.audioTracks.length >= 2 ? local.audioTracks : t.audioTracks;
}

/// Il y a un choix de langue audio à proposer (au moins deux versions).
bool hasAudioChoice(WidgetRef ref, Teaching t) => audioTracksFor(ref, t).length >= 2;

String audioTrackLabel(AppLocalizations l10n, AudioTrack a) {
  final name = audioLanguageName(a.language);
  if (a.automatic) return l10n.audioLanguageAutomatic(name);
  return a.dubbed ? l10n.audioLanguageDubbed(name) : l10n.audioLanguageOriginal(name);
}

/// Langue du son joué : pour le lecteur audio, celle du fichier chargé ; pour la vidéo, celle de la
/// version choisie.
String? currentAudioLanguage(WidgetRef ref, Teaching t, {bool audio = false}) {
  if (audio) {
    final loaded = ref.read(playerProvider).audioLanguage;
    if (loaded != null && ref.read(playerProvider).teaching?.id == t.id) return loaded;
  }
  return playedAudioLanguage(t, ref.read(audioLanguageProvider));
}

/// Choix d'une langue : mémorisé (global) ; les lecteurs rechargent alors la source à la même position.
/// Hors ligne, sur un message téléchargé dans une autre langue : message clair, rien ne change.
Future<void> chooseAudioLanguage(BuildContext context, WidgetRef ref, Teaching t, String language) async {
  final local = ref.read(downloadsProvider)[t.id];
  if (local != null) {
    final now = ref.read(playerProvider);
    final have = (now.teaching?.id == t.id ? now.audioLanguage : null) ?? local.language;
    if (have != null && have != language) {
      await ref.read(networkKindProvider.notifier).refresh();
      if (ref.read(networkKindProvider) == NetworkKind.offline) {
        if (context.mounted) showToast(context, context.l10n.audioLanguageOffline(audioLanguageName(have)), kind: BannerKind.notice);
        return;
      }
    }
  }
  ref.read(audioLanguageChoiceProvider.notifier).set(language);
}

/// Menu « Langue audio » : « Français (original) » / « English (doublé) ».
Future<void> showAudioLanguageSheet(BuildContext context, WidgetRef ref, Teaching t, {bool audio = false}) {
  final l10n = context.l10n;
  final tracks = audioTracksFor(ref, t);
  final current = currentAudioLanguage(ref, t, audio: audio);
  return showCupertinoModalPopup<void>(
    context: context,
    useRootNavigator: true,
    builder: (sheet) => CupertinoActionSheet(
      title: Text(l10n.audioLanguageTitle),
      message: Text(l10n.audioLanguageNote),
      actions: [
        for (final a in tracks)
          CupertinoActionSheetAction(
            key: ValueKey('audio-language-option-${a.language}'),
            isDefaultAction: current == a.language,
            onPressed: () {
              Navigator.pop(sheet);
              chooseAudioLanguage(context, ref, t, a.language);
            },
            child: Text(current == a.language ? '✓ ${audioTrackLabel(l10n, a)}' : audioTrackLabel(l10n, a)),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: Text(l10n.commonCancel)),
    ),
  );
}

/// « Doublé EN » sur la fiche du message, « Doublage automatique EN » pour une voix de synthèse
/// (rien sans version doublée).
class DubbedBadge extends StatelessWidget {
  const DubbedBadge({super.key, required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context) {
    final dubbed = teaching.dubbedTracks;
    if (dubbed.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final l10n = context.l10n;
    final codes = dubbed.map((a) => a.language.toUpperCase()).toSet().join(' · ');
    // Mention due au fidèle : la voix est une voix de synthèse
    final automatic = dubbed.every((a) => a.automatic);
    return Semantics(
      label: automatic ? l10n.dubbedBadgeAutomaticSemantics(codes) : l10n.dubbedBadgeSemantics(codes),
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('dubbed-badge'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: ShapeDecoration(color: c.accentSoft, shape: const StadiumBorder()),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(CupertinoIcons.waveform, size: 13, color: c.accentText),
          const SizedBox(width: 5),
          Flexible(
            child: Text(automatic ? l10n.dubbedBadgeAutomatic(codes) : l10n.dubbedBadge(codes),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1Emphasized.tint(c.accentText)),
          ),
        ]),
      ),
    );
  }
}
