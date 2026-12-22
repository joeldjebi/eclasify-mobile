import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import 'spinner.dart';
import '../core/player/playback_close.dart';
import '../core/player/player_controller.dart';
import '../core/player/video_controller.dart';
import 'haptics.dart';
import 'tab_reselect.dart';
import 'tokens.dart';
import 'motion.dart';
import 'widgets.dart';
import '../core/i18n/i18n.dart';
import '../features/impact/testify_prompt.dart';
import '../features/servants/servant_widgets.dart' show ServantTabIcon;
import '../core/servants/servant_state.dart';
import 'offline.dart';

/// Arrête la lecture (audio ou vidéo) en gardant la position de reprise ; si elle jouait,
/// bannière « Lecture arrêtée · Annuler » qui la rétablit au même endroit.
///
/// Rien n'est attendu : les lecteurs sont vidés tout de suite (mini-lecteurs masqués), l'arrêt
/// des lecteurs natifs se termine en arrière-plan. Pour le lecteur plein écran, voir [closePlayer]
/// (features/player/leave_player.dart), qui quitte d'abord l'écran.
void stopPlaybackWithUndo(BuildContext context, WidgetRef ref) {
  Haptics.light();
  // Conteneur des fournisseurs : il reste valable après la disparition du mini-lecteur
  final container = ProviderScope.containerOf(context, listen: false);
  stopPlaybackIn(container, overlay: Overlay.maybeOf(context, rootOverlay: true));
}

/// Arrêt avec « Annuler », à partir du conteneur des fournisseurs (le widget d'origine peut
/// déjà avoir disparu, par exemple le lecteur plein écran qu'on vient de quitter).
void stopPlaybackIn(ProviderContainer container, {OverlayState? overlay}) {
  final undo = closePlayback(container);
  if (undo == null || !undo.wasPlaying) return;
  showBanner(
    null,
    AppLanguage.l10n.shellPlaybackStopped,
    overlay: overlay,
    action: AppLanguage.l10n.shellUndo,
    duration: const Duration(seconds: 4),
    onAction: () => restorePlayback(container, undo),
  );
}

/// Cadre principal : contenu de l'onglet, mini-lecteur flottant et barre d'onglets translucides.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const tabs = [
    (icon: CupertinoIcons.house, active: CupertinoIcons.house_fill),
    (icon: CupertinoIcons.compass, active: CupertinoIcons.compass_fill),
    (icon: CupertinoIcons.chart_bar, active: CupertinoIcons.chart_bar_fill),
    (icon: CupertinoIcons.collections, active: CupertinoIcons.collections_solid),
  ];

  /// 5ᵉ onglet « Mon espace » (serviteur de Dieu). Sa branche existe toujours dans le routeur, à ce
  /// numéro fixe ; la barre ne le montre que si le profil est validé ou suspendu.
  static const spaceTab = 4;

  /// Libellé de l'onglet [i] (Accueil, Explorer, Tendances, Bibliothèque, Mon espace), dans la langue de l'app.
  static String tabLabel(AppLocalizations l10n, int i) =>
      [l10n.shellTabHome, l10n.shellTabExplore, l10n.shellTabTrending, l10n.shellTabLibrary, l10n.shellTabSpace][i];

  /// Toucher un onglet : l'ouvrir ; déjà ouvert sur une sous-page : revenir à sa racine ; déjà à
  /// sa racine : remonter la page en haut, en douceur (comme sur iOS).
  void _onTab(BuildContext context, WidgetRef ref, int i) {
    if (shell.currentIndex != i) {
      Haptics.selection();
      shell.goBranch(i);
      return;
    }
    final root = shell.route.branches[i].defaultRoute?.path;
    final here = GoRouter.of(context).state.uri.path;
    if (root != null && here == root) {
      ref.read(tabReselectProvider.notifier).reselect(i);
    } else {
      shell.goBranch(i, initialLocation: true);
    }
  }

  /// Hauteur de la barre d'onglets (sans la zone de sécurité du bas).
  static const tabBarHeight = 54.0;
  static const miniPlayerHeight = 64.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final showingVideo = ref.watch(videoProvider.select((v) => v.showingVideo));
    final hasTrack = showingVideo || ref.watch(playerProvider.select((p) => p.teaching != null));
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    // « Mon espace » : seulement pour un profil de serviteur validé ou suspendu. Quand il disparaît
    // alors qu'il est ouvert (profil repassé en vérification, déconnexion), retour à l'accueil.
    final showSpace = ref.watch(servantProfileProvider.select(servantTabVisibleOf));
    final visible = [for (var i = 0; i < tabs.length; i++) i, if (showSpace) spaceTab];
    // On attend que le profil soit chargé (sinon l'onglet serait refermé avant d'apparaître) et qu'aucune
    // page ne soit ouverte par-dessus (goBranch les fermerait) : la barre se reconstruit quand elle redevient visible.
    final spaceKnown = ref.watch(servantProfileProvider.select((p) => p.hasValue));
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    if (!showSpace && spaceKnown && onTop && shell.currentIndex == spaceTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && shell.currentIndex == spaceTab) shell.goBranch(0);
      });
    }
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(children: [
        // Le contenu garde de la place pour la barre d'onglets et le mini-lecteur
        MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: MediaQuery.paddingOf(context)
                .copyWith(bottom: bottomInset + tabBarHeight + (hasTrack ? miniPlayerHeight + 8 : 0)),
          ),
          child: shell,
        ),
        // État du réseau : « Hors connexion », puis « Connexion rétablie » au retour
        Positioned(
          left: 16,
          right: 16,
          bottom: bottomInset + tabBarHeight + 10 + (hasTrack ? miniPlayerHeight + 8 : 0),
          child: const IgnorePointer(child: ConnectionBanner()),
        ),
        // Relance « Ce message vous a parlé ? » : bannière posée au-dessus du mini-lecteur
        if (hasTrack)
          Positioned(
            left: 8,
            right: 8,
            bottom: bottomInset + tabBarHeight + 6 + miniPlayerHeight + 8,
            child: const TestimonyPromptBanner(),
          ),
        Positioned(
          left: 8,
          right: 8,
          bottom: bottomInset + tabBarHeight + 6,
          // Apparition et disparition animées (ressort)
          child: AnimatedSwitcher(
            duration: AppMotion.move(context, AppMotion.slow),
            switchInCurve: AppMotion.curve(context, AppMotion.spring),
            switchOutCurve: AppMotion.exit,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(position: Tween(begin: const Offset(0, 0.6), end: Offset.zero).animate(anim), child: child),
            ),
            // Mini-lecteurs de hauteur fixe : taille du texte bornée à 1,3×
            child: !hasTrack
                ? const SizedBox.shrink(key: ValueKey('none'))
                : MediaQuery.withClampedTextScaling(
                    key: ValueKey(showingVideo ? 'video' : 'audio'),
                    maxScaleFactor: 1.3,
                    child: showingVideo ? const MiniVideoPlayer() : const MiniPlayer(),
                  ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Glass(
            child: Padding(
              padding: EdgeInsets.only(top: 6, bottom: bottomInset > 0 ? bottomInset : 6),
              child: SizedBox(
                height: tabBarHeight - 6,
                child: Row(
                  children: [
                    for (final i in visible)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: shell.currentIndex == i,
                          label: tabLabel(context.l10n, i),
                          excludeSemantics: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _onTab(context, ref, i),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              if (i == spaceTab)
                                ServantTabIcon(selected: shell.currentIndex == i)
                              else
                                Icon(
                                  shell.currentIndex == i ? tabs[i].active : tabs[i].icon,
                                  size: 24,
                                  color: shell.currentIndex == i ? c.label : c.secondaryLabel,
                                ),
                              const SizedBox(height: 3),
                              // Libellés d'onglets : taille du texte bornée (barre de hauteur fixe, comme sur iOS)
                              MediaQuery.withClampedTextScaling(
                                maxScaleFactor: 1.0,
                                child: Text(
                                  tabLabel(context.l10n, i),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.caption2Emphasized.copyWith(
                                    fontSize: 10.5,
                                    fontWeight: shell.currentIndex == i ? FontWeight.w700 : FontWeight.w500,
                                    color: shell.currentIndex == i ? c.label : c.secondaryLabel,
                                  ),
                                ),
                              ),
                            ]),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Enveloppe commune des mini-lecteurs : verre flouté arrondi, toucher = ouvrir, glisser vers le
/// haut = ouvrir, glisser vers le bas ou sur le côté = fermer la lecture.
class _MiniFrame extends ConsumerStatefulWidget {
  const _MiniFrame({required this.onOpen, required this.child});
  final VoidCallback onOpen;
  final Widget child;
  @override
  ConsumerState<_MiniFrame> createState() => _MiniFrameState();
}

class _MiniFrameState extends ConsumerState<_MiniFrame> {
  double _dy = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Dismissible(
      key: const ValueKey('mini-player'),
      direction: DismissDirection.horizontal,
      onDismissed: (_) => stopPlaybackWithUndo(context, ref),
      child: GestureDetector(
        onTap: widget.onOpen,
        onVerticalDragUpdate: (d) => setState(() => _dy = (_dy + d.delta.dy).clamp(-30.0, 80.0)),
        onVerticalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          final dy = _dy;
          setState(() => _dy = 0);
          if (v < -200 || dy < -24) {
            widget.onOpen();
          } else if (v > 300 || dy > 40) {
            stopPlaybackWithUndo(context, ref);
          }
        },
        child: AnimatedSlide(
          offset: Offset(0, _dy / AppShell.miniPlayerHeight),
          duration: _dy == 0 ? AppMotion.move(context, AppMotion.normal) : Duration.zero,
          curve: AppMotion.curve(context, AppMotion.spring),
          child: Container(
            height: AppShell.miniPlayerHeight,
            decoration: ShapeDecoration(
              shape: AppRadius.shape(AppRadius.lg),
              shadows: AppShadow.raised(c),
            ),
            child: Glass(shape: AppRadius.shape(AppRadius.lg), child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// Bouton « Fermer » d'un mini-lecteur (cible de 44 pt).
class _CloseButton extends ConsumerWidget {
  const _CloseButton();
  @override
  Widget build(BuildContext context, WidgetRef ref) => CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: () => stopPlaybackWithUndo(context, ref),
        child: Icon(CupertinoIcons.xmark, color: context.colors.secondaryLabel, size: 20, semanticLabel: context.l10n.shellClosePlayer),
      );
}

/// Mini-lecteur audio au-dessus des onglets.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final now = ref.watch(playerProvider);
    final t = now.teaching;
    if (t == null) return const SizedBox.shrink();
    return _MiniFrame(
      onOpen: () => context.push('/player'),
      child: Stack(children: [
        Row(children: [
          const SizedBox(width: 8),
          Cover(seed: t.id, imageUrl: t.coverUrl, size: 46, radius: AppRadius.sm, label: null),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.copyWith(fontWeight: FontWeight.w600)),
                Text('${t.preacher.fullName} · ${t.org.shortName}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
              ],
            ),
          ),
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: () {
              Haptics.light();
              ref.read(playerProvider.notifier).toggle();
            },
            child: now.loading
                ? const AppSpinner()
                : Icon(now.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                    color: c.label, size: 26, semanticLabel: now.playing ? context.l10n.uiPause : context.l10n.uiPlay),
          ),
          const _CloseButton(),
          const SizedBox(width: 2),
        ]),
        Positioned(
          left: 14,
          right: 14,
          bottom: 0,
          child: ThinProgress(value: now.progress, height: 2.5),
        ),
      ]),
    );
  }
}

/// Mini-lecteur vidéo (la vidéo continue pendant la navigation, comme sur YouTube).
class MiniVideoPlayer extends ConsumerWidget {
  const MiniVideoPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final session = ref.watch(videoProvider);
    final ctrl = session.controller;
    final t = session.teaching;
    if (ctrl == null || t == null) return const SizedBox.shrink();
    final video = ref.read(videoProvider.notifier);
    return _MiniFrame(
      onOpen: () => context.push('/video'),
      child: ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: ctrl,
        builder: (_, v, _) => Stack(children: [
          Row(children: [
            ClipRSuperellipse(
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(AppRadius.lg)),
              child: SizedBox(
                width: 114,
                height: AppShell.miniPlayerHeight,
                child: ColoredBox(
                  color: AppColors.videoBackground,
                  child: MiniVideoFrame(controller: ctrl, value: v, posterUrl: t.coverWideUrl, squareUrl: t.coverUrl, seed: t.id),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.copyWith(fontWeight: FontWeight.w600)),
                Text('${t.preacher.fullName} · ${t.org.shortName}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
              ]),
            ),
            CupertinoButton(
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 44),
              onPressed: () {
                Haptics.light();
                video.toggle();
              },
              child: Icon(v.isPlaying ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                  color: c.label, size: 24, semanticLabel: v.isPlaying ? context.l10n.uiPause : context.l10n.uiPlay),
            ),
            const _CloseButton(),
            const SizedBox(width: 2),
          ]),
          Positioned(
            left: 0,
            bottom: 0,
            width: 114,
            child: ThinProgress(
              value: v.duration.inMilliseconds == 0 ? 0 : v.position.inMilliseconds / v.duration.inMilliseconds,
              height: 2.5,
            ),
          ),
        ]),
      ),
    );
  }
}

/// Image du mini-lecteur vidéo : la vidéo elle-même (même contrôleur que le lecteur plein écran,
/// donc même position, sans rechargement), recadrée pour remplir la vignette. Taille de la vidéo
/// inconnue (0 × 0, certains flux au démarrage) : cadre 16:9 au lieu d'une image invisible.
/// Avant la première image ou en cas d'erreur : l'affiche, avec un indicateur de chargement.
class MiniVideoFrame extends StatelessWidget {
  const MiniVideoFrame({super.key, required this.controller, required this.value, required this.seed, this.posterUrl, this.squareUrl});
  final VideoPlayerController controller;
  final VideoPlayerValue value;
  final String seed;
  final String? posterUrl;
  final String? squareUrl;

  @override
  Widget build(BuildContext context) {
    if (!value.isInitialized || value.hasError) {
      return Stack(fit: StackFit.expand, children: [
        WideCover(seed: seed, imageUrl: posterUrl, squareUrl: squareUrl, radius: 0),
        if (!value.hasError) const Center(child: AppSpinner(color: AppColors.onMedia)),
      ]);
    }
    final size = value.size.isEmpty ? const Size(16, 9) : value.size;
    return FittedBox(
      key: const ValueKey('mini-video'),
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: size.width, height: size.height, child: VideoPlayer(controller)),
    );
  }
}
