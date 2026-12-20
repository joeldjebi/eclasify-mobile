import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../shop/shop_linked_card.dart';
import '../../ui/spinner.dart';
import '../../core/api/catalog.dart';
import '../../core/api/counts.dart';
import '../../core/api/engagement_state.dart';
import '../../core/api/models.dart';
import '../../core/player/downloads.dart';
import '../../core/player/playback_options.dart';
import '../../core/player/player_controller.dart';
import '../../core/player/sleep_timer.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/motion.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../common/teaching_actions.dart';
import '../common/teaching_tiles.dart' show PreacherAvatar, ChurchTag;
import '../comments/comments_sheet.dart';
import '../impact/impact_widgets.dart';
import '../impact/testify_prompt.dart';
import '../../core/testimony/testimony_prompt.dart';
import 'playback_sheets.dart';
import '../servants/servant_widgets.dart' show ServantTag, toggleServantFollow;
import 'leave_player.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/language_badge.dart';
import 'subtitles_ui.dart';

/// Lecteur audio plein écran, sans défilement : la pochette se dimensionne selon la hauteur
/// disponible pour que les commandes, les options et « Semer » restent toujours visibles.
/// Chevron : réduire (glisser vers le bas aussi) ; croix : arrêter et fermer.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});
  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  double? _dragging;
  bool _transcript = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = ref.watch(playerProvider);
    final player = ref.read(playerProvider.notifier);
    final options = ref.watch(playbackOptionsProvider);
    final t = now.teaching;
    if (t == null) {
      // Plus rien à lire (lecture fermée, lien direct vers /player) : on quitte l'écran
      // au lieu d'un chargement sans fin
      leaveEmptyPlayer(context);
      return Scaffold(backgroundColor: c.background);
    }
    final sleep = ref.watch(sleepTimerProvider);
    final episodes = t.series == null ? null : ref.watch(seriesProvider(t.series!.id)).value?.teachings;
    final previous = episodes == null ? null : neighborInSeries(episodes, t.id, -1);
    final next = episodes == null ? null : neighborInSeries(episodes, t.id, 1);
    final promptShown = ref.watch(testimonyPromptProvider.select((p) => p != null && p.id == t.id));
    final linkedShown = ShopLinkedCard.shown(ref, t.id);
    final progress = _dragging ?? now.progress;
    final shown = now.duration * progress;
    final clockStyle = AppText.caption1.tint(c.secondaryLabel).tabular;
    final scale = MediaQuery.textScalerOf(context);

    final topBar = Row(children: [
      CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => reducePlayer(context),
        child: Icon(CupertinoIcons.chevron_down, color: c.label, size: 26, semanticLabel: context.l10n.playerCollapse),
      ),
      Expanded(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Column(children: [
            Text(t.series == null ? context.l10n.playerHeaderNowPlaying : (t.series!.isPodcast ? context.l10n.playerHeaderPodcast : context.l10n.playerHeaderSeries),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppText.caption2.copyWith(letterSpacing: 0.6, fontWeight: FontWeight.w600, color: c.secondaryLabel)),
            Text(t.series?.title ?? t.org.shortName,
                maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.footnoteEmphasized),
          ]),
        ),
      ),
      CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => closePlayer(context, ref),
        child: Icon(CupertinoIcons.xmark, color: c.label, size: 22, semanticLabel: context.l10n.playerStop),
      ),
    ]);

    Widget content(double cover) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          topBar,
          const SizedBox(height: 12),
          if (_transcript && t.subtitles.isNotEmpty)
            TranscriptPanel(teaching: t, position: shown, height: cover)
          else
          Center(
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: AppRadius.shape(AppRadius.md),
                shadows: AppShadow.soft(c),
              ),
              child: Cover(seed: t.id, imageUrl: t.coverUrl, label: t.series?.title ?? t.title, size: cover, radius: AppRadius.md, fontSize: 24),
            ),
          ),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Langue du message, si elle diffère de celle de l'interface
            Padding(padding: const EdgeInsets.only(top: 6), child: ContentLanguageBadge(language: t.language, trailingGap: 8)),
            Expanded(child: Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title3.copyWith(fontWeight: FontWeight.w700))),
            // Commentaires (masqués si le serveur ne les propose pas encore). Le témoignage
            // s'ouvre par « Témoigner », sous le lecteur.
            CommentsButton(teaching: t),
            _LikeButton(teaching: t),
          ]),
          const SizedBox(height: 6),
          _PreacherRow(teaching: t),
          const SizedBox(height: 4),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              activeTrackColor: c.accent,
              inactiveTrackColor: c.track,
              thumbColor: c.accent,
              overlayShape: SliderComponentShape.noOverlay,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            ),
            child: SizedBox(
              height: 30,
              child: Slider(
                value: progress,
                semanticFormatterCallback: (v) => formatClock(now.duration * v),
                onChanged: (v) => setState(() => _dragging = v),
                onChangeEnd: (v) {
                  player.seekTo(v);
                  setState(() => _dragging = null);
                },
              ),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(formatClock(shown), style: clockStyle),
            Text('-${formatClock(now.duration - shown)}', style: clockStyle),
          ]),
          // Commandes principales : précédent, recul, lecture, avance, suivant
          Row(
            mainAxisAlignment: episodes == null ? MainAxisAlignment.spaceEvenly : MainAxisAlignment.spaceBetween,
            children: [
              if (episodes != null)
                _ControlButton(
                  icon: CupertinoIcons.backward_end_fill,
                  label: context.l10n.playerPreviousEpisode,
                  size: 24,
                  onPressed: previous == null ? null : () => player.play(previous),
                ),
              _ControlButton(
                icon: skipBackIcon(options.skipBack),
                label: context.l10n.playerSkipBack(options.skipBack),
                onPressed: player.skipBackward,
                onLongPress: () => showSkipSheet(context),
              ),
              Semantics(
                button: true,
                label: now.playing ? context.l10n.playerPause : context.l10n.playerPlay,
                excludeSemantics: true,
                child: Pressable(
                  scale: 0.92,
                  onTap: () {
                    Haptics.light();
                    player.toggle();
                  },
                  // Proportions d'Apple Musique / Podcasts : cercle de 64 pt, icône de 28 pt
                  child: Container(
                    width: 64,
                    height: 64,
                    // Commande opaque et contrastée (bleu d'action plein)
                    decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                    child: now.loading
                        ? AppSpinner(color: c.onAccent)
                        : Icon(now.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, color: c.onAccent, size: 28),
                  ),
                ),
              ),
              _ControlButton(
                icon: skipForwardIcon(options.skipForward),
                label: context.l10n.playerSkipForward(options.skipForward),
                onPressed: player.skipForward,
                onLongPress: () => showSkipSheet(context),
              ),
              if (episodes != null)
                _ControlButton(
                  icon: CupertinoIcons.forward_end_fill,
                  label: context.l10n.playerNextEpisode,
                  size: 24,
                  onPressed: next == null ? null : () => player.play(next),
                ),
            ],
          ),
          const SizedBox(height: 6),
          // Options sur le lecteur : vitesse, minuteur, boucle, file d'attente, et « … » pour le reste
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: PlayerShortcut(
                label: context.l10n.playerSpeedShort,
                semanticLabel: context.l10n.playerSpeedSemantics(PlaybackSpeed.label(options.speed)),
                active: options.speed != 1.0,
                onPressed: () => showSpeedSheet(context),
                child: Text(PlaybackSpeed.label(options.speed),
                    maxLines: 1,
                    style: AppText.subheadlineEmphasized.tabular.copyWith(color: options.speed != 1.0 ? c.accentText : c.label)),
              ),
            ),
            Expanded(
              child: sleep.active
                  ? SleepCountdown(
                      builder: (left) => PlayerShortcut(
                        label: left == null ? context.l10n.playerSleepEndShort : formatClock(left),
                        semanticLabel: context.l10n.playerSleepSemantics(sleepLabel(sleep, left)),
                        active: true,
                        onPressed: () => showSleepSheet(context, ref),
                        child: const Icon(CupertinoIcons.moon_fill),
                      ),
                    )
                  : PlayerShortcut(
                      label: context.l10n.playerSleepShort,
                      semanticLabel: context.l10n.playerSleepOffSemantics,
                      onPressed: () => showSleepSheet(context, ref),
                      child: const Icon(CupertinoIcons.moon),
                    ),
            ),
            Expanded(
              child: PlayerShortcut(
                label: context.l10n.playerLoopShort,
                semanticLabel: options.repeatOne ? context.l10n.playerLoopOnSemantics : context.l10n.playerLoopOffSemantics,
                active: options.repeatOne,
                onPressed: () => ref.read(playbackOptionsProvider.notifier).setRepeatOne(!options.repeatOne),
                child: const Icon(CupertinoIcons.repeat_1),
              ),
            ),
            Expanded(
              child: PlayerShortcut(
                label: context.l10n.playerUpNextShort,
                semanticLabel: context.l10n.playerQueue,
                active: t.series != null && options.autoplayNext,
                onPressed: () => showQueueSheet(context, t, onPick: player.play),
                child: const Icon(CupertinoIcons.list_bullet),
              ),
            ),
            if (t.subtitles.isNotEmpty)
              Expanded(
                child: PlayerShortcut(
                  key: const ValueKey('transcript-button'),
                  label: context.l10n.transcriptShort,
                  semanticLabel: context.l10n.transcriptTitle,
                  active: _transcript,
                  onPressed: () => setState(() => _transcript = !_transcript),
                  child: const Icon(CupertinoIcons.captions_bubble),
                ),
              ),
            Expanded(
              child: PlayerShortcut(
                label: context.l10n.playerMoreShort,
                semanticLabel: context.l10n.playerMoreOptions,
                onPressed: () => _showOptions(context, t),
                child: const Icon(CupertinoIcons.ellipsis),
              ),
            ),
          ]),
          if (now.error != null)
            Text(now.error!, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppText.footnote.tint(c.secondaryLabel)),
          const SizedBox(height: 10),
          // Relance « Ce message vous a parlé ? » (une seule fois par message et par fidèle)
          TestimonyPromptCard(teaching: t),
          if (promptShown) const SizedBox(height: 8),
          if (linkedShown) ...[
            ShopLinkedCard(teachingId: t.id),
            const SizedBox(height: 8),
          ],
          Row(children: [
            _ShareAction(teaching: t),
            const SizedBox(width: 8),
            _SquareAction(
              key: const ValueKey('audio-testify'),
              icon: testifyIcon,
              label: context.l10n.testifyActionLabel,
              onPressed: () => openTestimony(context, ref, t),
            ),
            const SizedBox(width: 8),
            _DownloadAction(teaching: t),
            // Pas de semences sur la chaîne d'un serviteur
            if (t.servant == null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(
                  label: context.l10n.playerSow,
                  icon: CupertinoIcons.leaf_arrow_circlepath,
                  height: 48,
                  onPressed: () => context.push('/seed/${t.id}'),
                ),
              ),
            ],
          ]),
        ]);

    return Scaffold(
      backgroundColor: c.background,
      body: DecoratedBox(
        // Léger voile gris en haut, fondu dans le fond (maquette « Blanc épuré »)
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c.secondaryBackground, c.background],
            stops: const [0, 0.6],
          ),
        ),
        child: SafeArea(
          child: GestureDetector(
            // Glisser vers le bas : réduire (la lecture continue dans le mini-lecteur)
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) > 500) reducePlayer(context);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: LayoutBuilder(builder: (context, box) {
                // Hauteur prise par tout ce qui n'est pas la pochette (texte à la taille choisie)
                final rest = 44 + 12 + 16 + scale.scale(56) + 6 + 46 + 4 + 30 + scale.scale(16) + 64 + 6 +
                    (52 + scale.clamp(maxScaleFactor: 1.2).scale(14)) + 10 + 48 + (now.error == null ? 0 : scale.scale(36)) + (promptShown ? 150 : 0) + (linkedShown ? scale.clamp(maxScaleFactor: 1.3).scale(44) + 8 : 0);
                final cover = (box.maxHeight - rest).clamp(96.0, (box.maxWidth - 8).clamp(96.0, 380.0));
                // Filet de sécurité : si la place manque encore (très petit écran), tout se réduit un peu
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topCenter,
                  child: SizedBox(width: box.maxWidth, child: content(cover)),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  void _openOrg(Teaching t) => t.servant != null
      ? leavePlayerTo(context, () => context.openServant(t.servant!.pageKey), '/servants/${t.servant!.pageKey}')
      : leavePlayerTo(context, () => context.openOrg(t.org.slug), '/explore/org/${t.org.slug}');

  void _showOptions(BuildContext context, Teaching t) => showPlayerOptions(
        context,
        ref,
        teaching: t,
        isVideo: false,
        onOpenOrg: () => _openOrg(t),
        onOpenSeries: () => leavePlayerTo(context, () => context.openSeries(t.series!.id), '/explore/series/${t.series!.id}'),
        onStop: () => closePlayer(context, ref),
      );
}

/// ♥ J'aime avec le nombre (connexion requise pour aimer).
class _LikeButton extends ConsumerWidget {
  const _LikeButton({required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = ref.watch(likesProvider.select((m) => m[teaching.id]));
    final liked = s?.liked ?? teaching.likedByMe;
    final count = s?.count ?? teaching.likeCount;
    return Semantics(
      button: true,
      toggled: liked,
      label: liked ? context.l10n.playerUnlike : context.l10n.playerLike,
      value: count == null ? null : '$count',
      excludeSemantics: true,
      child: CupertinoButton(
        padding: const EdgeInsets.only(left: 8),
        minimumSize: const Size(44, 44),
        onPressed: () => toggleLike(context, ref, teaching),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AnimatedSwitcher(
            duration: AppMotion.move(context, AppMotion.normal),
            transitionBuilder: (child, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: AppMotion.curve(context, AppMotion.spring)), child: child),
            child: Icon(liked ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
                key: ValueKey(liked), size: 26, color: liked ? c.accentText : c.label),
          ),
          if (count != null && count > 0)
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Text(formatCount(count), style: AppText.caption2Emphasized.tint(c.secondaryLabel).tabular),
            ),
        ]),
      ),
    );
  }
}

/// Pasteur (photo, nom, église ✓) : une touche ouvre sa page ; Suivre à droite.
class _PreacherRow extends ConsumerWidget {
  const _PreacherRow({required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = teaching;
    final sv = t.servant;
    final following = sv != null
        ? ref.watch(followedServantsProvider.select((l) => l.any((x) => x.id == sv.id)))
        : ref.watch(followedPreachersProvider).any((p) => p.id == t.preacher.id);
    return Row(children: [
      Expanded(
        child: Semantics(
          button: true,
          label: '${t.preacher.fullName}, ${t.org.shortName}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => sv != null
                ? leavePlayerTo(context, () => context.openServant(sv.pageKey), '/servants/${sv.pageKey}')
                : t.preacher.id.isEmpty
                ? leavePlayerTo(context, () => context.openOrg(t.org.slug), '/explore/org/${t.org.slug}')
                : leavePlayerTo(context, () => context.openPreacher(t.preacher.id), '/explore/preacher/${t.preacher.id}'),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(children: [
                PreacherAvatar(person: t.preacher, size: 32),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(t.preacher.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w600)),
                ),
                Text(' · ', style: AppText.subheadline.tint(c.secondaryLabel)),
                Flexible(
                  child: sv != null
                      ? ServantTag(servant: sv, style: AppText.subheadline.tint(c.secondaryLabel), badgeSize: 13)
                      : ChurchTag(org: t.org, style: AppText.subheadline.tint(c.secondaryLabel), badgeSize: 13),
                ),
              ]),
            ),
          ),
        ),
      ),
      if (sv != null) ...[
        const SizedBox(width: 8),
        FollowButton(key: const ValueKey('player-follow-servant'), compact: true, following: following, onPressed: () => toggleServantFollow(context, ref, sv)),
      ] else if (t.preacher.id.isNotEmpty) ...[
        const SizedBox(width: 8),
        FollowButton(
          compact: true,
          following: following,
          onPressed: () async {
            if (!following && !await requireLogin(context, ref, reason: context.l10n.playerFollowReason(t.preacher.fullName))) return;
            togglePreacherFollow(ref, t.preacher);
          },
        ),
      ],
    ]);
  }
}

/// Petit bouton carré à coins continus (Partager, Télécharger) à côté de « Semer » : icône
/// seule, suivie du compteur ([count], masqué à 0) ; [label] est dit par VoiceOver.
class _SquareAction extends StatelessWidget {
  const _SquareAction({super.key, required this.icon, required this.label, required this.onPressed, this.count, this.active = false});
  final IconData icon;
  final String label;
  final int? count;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = count ?? 0;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(48, 48),
        onPressed: onPressed,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: ShapeDecoration(color: active ? c.accentSoft : c.fill, shape: AppRadius.shape(AppRadius.md)),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 20, color: active ? c.accentText : c.label),
            if (n > 0) ...[
              const SizedBox(width: 5),
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Text(formatCount(n), maxLines: 1, style: AppText.footnoteEmphasized.tint(active ? c.accentText : c.label).tabular),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Partager : icône + nombre de partages.
class _ShareAction extends ConsumerWidget {
  const _ShareAction({required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = watchShareCount(ref, teaching);
    return _SquareAction(
      key: const ValueKey('audio-share'),
      icon: CupertinoIcons.square_arrow_up,
      count: n,
      label: actionCountLabel(context.l10n.commonShare, n, context.l10n.playerShareOne, context.l10n.playerShareMany),
      onPressed: () => shareTeaching(context, ref, teaching),
    );
  }
}

/// Télécharger : icône + nombre de téléchargements ; la taille (« 18 Mo ») est dite par
/// VoiceOver et affichée dans la confirmation ; coche une fois disponible hors ligne.
class _DownloadAction extends ConsumerStatefulWidget {
  const _DownloadAction({required this.teaching});
  final Teaching teaching;
  @override
  ConsumerState<_DownloadAction> createState() => _DownloadActionState();
}

class _DownloadActionState extends ConsumerState<_DownloadAction> {
  int? _size;

  @override
  void initState() {
    super.initState();
    // Estimation immédiate d'après la durée (≈ 64 kbit/s), sans requête réseau
    final d = widget.teaching.durationSec;
    _size = d == null || d <= 0 ? null : d * 8000;
  }

  @override
  Widget build(BuildContext context) {
    final downloaded = ref.watch(downloadsProvider).containsKey(widget.teaching.id);
    final n = watchDownloadCount(ref, widget.teaching);
    final action = downloaded
        ? context.l10n.playerAvailableOffline
        : (_size == null ? context.l10n.playerDownload : context.l10n.playerDownloadWithSize(formatBytes(_size!)));
    return _SquareAction(
      key: const ValueKey('audio-download'),
      icon: downloaded ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.arrow_down_circle,
      count: n,
      label: actionCountLabel(action, n, context.l10n.playerDownloadOne, context.l10n.playerDownloadMany),
      active: downloaded,
      onPressed: () => downloadTeaching(context, ref, widget.teaching),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({required this.icon, required this.label, required this.onPressed, this.onLongPress, this.size = 30});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onLongPress: onLongPress,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        // Zone de touche de 44 pt au moins, quelle que soit la taille de l'icône
        minimumSize: const Size(44, 44),
        onPressed: onPressed == null
            ? null
            : () {
                Haptics.selection();
                onPressed!();
              },
        child: Icon(icon, size: size, color: onPressed == null ? c.tertiaryLabel : c.label, semanticLabel: label),
      ),
    );
  }
}
