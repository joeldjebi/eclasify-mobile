import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/impact.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/player/player_controller.dart';
import '../../core/player/video_controller.dart';
import '../../core/testimony/testimony_prompt.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'impact_widgets.dart';

// Relance « Ce message vous a parlé ? 🙏 » : une carte douce, une seule fois par message et par
// fidèle (voir testimony_prompt.dart), et l'action « Témoigner » des lecteurs.

/// Icône de l'action « Témoigner » (main levée : on lève la main pour témoigner).
const testifyIcon = CupertinoIcons.hand_raised;

IconData formatIcon(TestimonyFormat f) => switch (f) {
      TestimonyFormat.text => CupertinoIcons.pencil,
      TestimonyFormat.voice => CupertinoIcons.mic,
      TestimonyFormat.video => CupertinoIcons.videocam,
    };

/// Carte « Ce message vous a parlé ? 🙏 » avec le titre du message et les choix Écrire, Note vocale,
/// Vidéo. Visible seulement pour le message concerné ([teaching]) tant que la relance est ouverte ;
/// elle ne revient jamais après « Plus tard » ou un choix. [banner] : version posée au-dessus du mini-lecteur.
class TestimonyPromptCard extends ConsumerWidget {
  const TestimonyPromptCard({super.key, required this.teaching, this.banner = false});
  final Teaching teaching;
  final bool banner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(testimonyPromptProvider.select((t) => t?.id == teaching.id));
    if (!shown) return const SizedBox.shrink();
    return _PromptBody(teaching: teaching, banner: banner);
  }
}

class _PromptBody extends ConsumerWidget {
  const _PromptBody({required this.teaching, required this.banner});
  final Teaching teaching;
  final bool banner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    void choose(TestimonyFormat f) {
      ref.read(testimonyPromptProvider.notifier).dismiss();
      openTestimony(context, ref, teaching, format: f);
    }

    final card = Container(
      key: const ValueKey('testimony-prompt'),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: ShapeDecoration(
        color: c.accentSoft,
        shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.accentText.withValues(alpha: 0.25))),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.testifyPromptTitle, style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                // Le titre du message : la carte peut s'afficher hors de sa page (mini-lecteur)
                Text('« ${teaching.title} »', key: const ValueKey('prompt-title'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.tint(c.label)),
                if (!banner) ...[
                  const SizedBox(height: 4),
                  Text(l10n.testifyPromptBody, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.35)),
                ],
              ]),
            ),
          ),
          CupertinoButton(
            key: const ValueKey('prompt-later'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: () => ref.read(testimonyPromptProvider.notifier).dismiss(),
            child: Icon(CupertinoIcons.xmark, size: 16, color: c.secondaryLabel, semanticLabel: l10n.testifyPromptLater),
          ),
        ]),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Semantics(
            label: l10n.testifyFormatGroup,
            container: true,
            child: Row(children: [
              for (final f in TestimonyFormat.values) ...[
                if (f != TestimonyFormat.text) const SizedBox(width: 8),
                Expanded(child: _Choice(format: f, onTap: () => choose(f))),
              ],
            ]),
          ),
        ),
      ]),
    );
    return Semantics(label: l10n.testifyPromptRegion, container: true, child: card);
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.format, required this.onTap});
  final TestimonyFormat format;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final label = switch (format) {
      TestimonyFormat.text => l10n.testifyFormatText,
      TestimonyFormat.voice => l10n.testifyFormatVoice,
      TestimonyFormat.video => l10n.testifyFormatVideo,
    };
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        scale: 0.96,
        onTap: () {
          Haptics.selection();
          onTap();
        },
        child: Container(
          key: ValueKey('prompt-${format.api}'),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: ShapeDecoration(color: c.background, shape: StadiumBorder(side: BorderSide(color: c.separator))),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(formatIcon(format), size: 16, color: c.accentText),
            const SizedBox(width: 5),
            Flexible(
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.tint(c.label)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Bannière au-dessus du mini-lecteur : la même carte, pour le message en cours de lecture.
class TestimonyPromptBanner extends ConsumerWidget {
  const TestimonyPromptBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prompt = ref.watch(testimonyPromptProvider);
    if (prompt == null) return const SizedBox.shrink();
    final audioId = ref.watch(playerProvider.select((p) => p.teaching?.id));
    final videoId = ref.watch(videoProvider.select((v) => v.showingVideo ? v.teaching?.id : null));
    // Seulement pour le message qui joue dans le mini-lecteur
    if (prompt.id != audioId && prompt.id != videoId) return const SizedBox.shrink();
    return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: TestimonyPromptCard(teaching: prompt, banner: true));
  }
}
