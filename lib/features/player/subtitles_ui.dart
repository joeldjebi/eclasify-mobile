import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/player/subtitles.dart';
import '../../ui/tokens.dart';

String subtitleLanguageName(String code) => switch (code) {
      'fr' => 'Français',
      'en' => 'English',
      _ => code.toUpperCase(),
    };

String _trackName(AppLocalizations l10n, SubtitleTrack t) {
  final name = t.label.trim().isNotEmpty ? t.label.trim() : subtitleLanguageName(t.language);
  return t.translated ? '$name · ${l10n.subtitlesAutoTranslation}' : name;
}

/// Ligne de sous-titre posée sur l'image (lisible en plein écran et en mode sombre : texte blanc
/// sur fond noir translucide). Aucun chargement tant que les sous-titres sont désactivés.
class SubtitleOverlay extends ConsumerWidget {
  const SubtitleOverlay({super.key, required this.teaching, required this.position, this.show = true, this.bottom = 24, this.large = false});
  final bool show;
  final Teaching teaching;
  final Duration position;
  final double bottom;
  final bool large;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = show ? subtitleLanguageFor(ref, teaching) : null;
    final track = lang == null ? null : teaching.subtitleIn(lang);
    if (track == null) return const SizedBox.shrink();
    final cues = ref.watch(subtitleCuesProvider(SubtitleRequest(teaching.id, track.language, track.url))).value;
    if (cues == null) return const SizedBox.shrink();
    final i = activeCueIndex(cues, position);
    if (i < 0) return const SizedBox.shrink();
    return IgnorePointer(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, bottom),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: Container(
              key: const ValueKey('subtitle-line'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: const Color(0xB3000000), borderRadius: BorderRadius.circular(6)),
              child: Semantics(
                liveRegion: false,
                label: cues[i].text,
                excludeSemantics: true,
                child: Text(cues[i].text,
                    textAlign: TextAlign.center,
                    style: (large ? AppText.body : AppText.callout).copyWith(color: const Color(0xFFFFFFFF), fontWeight: FontWeight.w500, height: 1.3)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Menu « Sous-titres » : Désactivés / Français / English (+ « traduction automatique »). Le choix est mémorisé.
Future<void> showSubtitlesSheet(BuildContext context, WidgetRef ref, Teaching t) {
  final l10n = context.l10n;
  final current = subtitleLanguageFor(ref, t);
  void pick(BuildContext sheet, String choice) {
    ref.read(subtitleChoiceProvider.notifier).set(choice);
    Navigator.pop(sheet);
  }

  return showCupertinoModalPopup<void>(
    context: context,
    useRootNavigator: true,
    builder: (sheet) => CupertinoActionSheet(
      title: Text(l10n.subtitlesTitle),
      message: Text(l10n.subtitlesAutoNote),
      actions: [
        CupertinoActionSheetAction(
          key: const ValueKey('subtitles-option-off'),
          isDefaultAction: current == null,
          onPressed: () => pick(sheet, 'off'),
          child: Text(current == null ? '✓ ${l10n.subtitlesOff}' : l10n.subtitlesOff),
        ),
        for (final tr in t.subtitles)
          CupertinoActionSheetAction(
            key: ValueKey('subtitles-option-${tr.language}'),
            isDefaultAction: current == tr.language,
            onPressed: () => pick(sheet, tr.language),
            child: Text(current == tr.language ? '✓ ${_trackName(l10n, tr)}' : _trackName(l10n, tr)),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(sheet), child: Text(l10n.commonCancel)),
    ),
  );
}

/// « Sous-titres FR · EN » sur la fiche du message (rien sans piste).
class SubtitlesBadge extends StatelessWidget {
  const SubtitlesBadge({super.key, required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context) {
    if (teaching.subtitles.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final l10n = context.l10n;
    final codes = teaching.subtitles.map((s) => s.language.toUpperCase()).toSet().join(' · ');
    return Semantics(
      label: l10n.subtitlesBadgeSemantics(codes),
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('subtitles-badge'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: ShapeDecoration(color: c.accentSoft, shape: const StadiumBorder()),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(CupertinoIcons.captions_bubble, size: 13, color: c.accentText),
          const SizedBox(width: 5),
          Text(l10n.subtitlesBadge(codes), maxLines: 1, style: AppText.caption1Emphasized.tint(c.accentText)),
        ]),
      ),
    );
  }
}

/// Transcription de l'écran audio : ligne en cours, puis les deux suivantes atténuées ; le défilement
/// suit la lecture (la position vient du lecteur, la lecture en arrière-plan n'est pas touchée).
class TranscriptPanel extends ConsumerWidget {
  const TranscriptPanel({super.key, required this.teaching, required this.position, required this.height});
  final Teaching teaching;
  final Duration position;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final app = ref.watch(appLanguageProvider);
    final lang = transcriptLanguage(resolved: subtitleLanguageFor(ref, teaching, offlineFile: true), appLanguage: app, tracks: teaching.subtitles);
    final track = lang == null ? null : teaching.subtitleIn(lang);
    Widget body;
    if (track == null) {
      body = Text(l10n.transcriptUnavailable, textAlign: TextAlign.center, style: AppText.subheadline.tint(c.secondaryLabel));
    } else {
      final async = ref.watch(subtitleCuesProvider(SubtitleRequest(teaching.id, track.language, track.url)));
      final cues = async.value;
      if (cues == null) {
        body = async.hasError
            ? Text(l10n.transcriptUnavailable, textAlign: TextAlign.center, style: AppText.subheadline.tint(c.secondaryLabel))
            : const CupertinoActivityIndicator();
      } else if (cues.isEmpty) {
        body = Text(l10n.transcriptUnavailable, textAlign: TextAlign.center, style: AppText.subheadline.tint(c.secondaryLabel));
      } else {
        final cur = currentCueIndex(cues, position);
        final start = cur < 0 ? 0 : cur;
        final lines = [for (var k = start; k < start + 3 && k < cues.length; k++) (k, cues[k])];
        body = AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Column(
            key: ValueKey('transcript-$start'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (k, cue) in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(cue.text,
                      key: ValueKey(k == start && cur >= 0 ? 'transcript-current' : 'transcript-next-$k'),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: (k == start && cur >= 0 ? AppText.title3.copyWith(fontWeight: FontWeight.w700) : AppText.body).tint(k == start && cur >= 0 ? c.label : c.tertiaryLabel)),
                ),
            ],
          ),
        );
      }
    }
    return Container(
      key: const ValueKey('transcript-panel'),
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      alignment: Alignment.centerLeft,
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
      child: SingleChildScrollView(physics: const NeverScrollableScrollPhysics(), child: Align(alignment: Alignment.centerLeft, child: body)),
    );
  }
}
