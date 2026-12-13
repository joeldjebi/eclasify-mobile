import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:video_player/video_player.dart';

import '../core/player/player_controller.dart';
import '../core/player/video_controller.dart';
import 'tokens.dart';
import 'widgets.dart';

/// Cadre principal : contenu de l'onglet, mini-lecteur flottant, barre d'onglets.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const tabs = [
    (label: 'Accueil', icon: CupertinoIcons.house, active: CupertinoIcons.house_fill),
    (label: 'Explorer', icon: CupertinoIcons.search, active: CupertinoIcons.search),
    (label: 'Bibliothèque', icon: CupertinoIcons.collections, active: CupertinoIcons.collections_solid),
    (label: 'Profil', icon: CupertinoIcons.person, active: CupertinoIcons.person_fill),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showingVideo = ref.watch(videoProvider.select((v) => v.showingVideo));
    final hasTrack = showingVideo || ref.watch(playerProvider.select((p) => p.teaching != null));
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(children: [
        // Le contenu garde de la place pour la barre d'onglets et le mini-lecteur
        MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: MediaQuery.paddingOf(context).copyWith(bottom: bottomInset + 60 + (hasTrack ? 64 : 0)),
          ),
          child: shell,
        ),
        if (hasTrack)
          Positioned(
            left: 8,
            right: 8,
            bottom: bottomInset + 64,
            // Mini-lecteurs de hauteur fixe : taille du texte bornée à 1,3×
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: showingVideo ? const MiniVideoPlayer() : const MiniPlayer(),
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.only(top: 10, bottom: bottomInset > 0 ? bottomInset : 10),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x99121212), AppColors.bg],
                stops: [0, 0.4],
              ),
            ),
            child: Row(
              children: [
                for (var i = 0; i < tabs.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: shell.currentIndex == i,
                      label: tabs[i].label,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => shell.goBranch(i, initialLocation: i == shell.currentIndex),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(
                            shell.currentIndex == i ? tabs[i].active : tabs[i].icon,
                            size: 24,
                            color: shell.currentIndex == i ? AppColors.text : AppColors.textSecondary,
                          ),
                          const SizedBox(height: 4),
                          // Libellés d'onglets : taille du texte bornée plus bas (barre de hauteur fixe, comme sur iOS)
                          MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.2,
                            child: Text(
                              tabs[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption2Emphasized.copyWith(
                                color: shell.currentIndex == i ? AppColors.text : AppColors.textSecondary,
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
      ]),
    );
  }
}

/// Mini-lecteur au-dessus des onglets (maquette : fond doré sombre, barre de progression fine).
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(playerProvider);
    final t = now.teaching!;
    return GestureDetector(
      onTap: () => context.push('/player'),
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) < -200) context.push('/player');
      },
      child: Container(
        height: 56,
        decoration: BoxDecoration(color: AppColors.miniPlayer, borderRadius: BorderRadius.circular(8)),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Row(children: [
            const SizedBox(width: 8),
            Cover(seed: t.org.id, imageUrl: t.coverUrl, size: 40, radius: 4, label: null),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized),
                  Text(t.preacher.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.sand),
                ],
              ),
            ),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              onPressed: () => ref.read(playerProvider.notifier).toggle(),
              child: now.loading
                  ? const CupertinoActivityIndicator(color: Colors.white)
                  : Icon(now.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                      color: Colors.white, size: 24, semanticLabel: now.playing ? 'Pause' : 'Lecture'),
            ),
          ]),
          Positioned(
            left: 8,
            right: 8,
            bottom: 0,
            child: ThinProgress(value: now.progress, height: 2, color: Colors.white, track: const Color(0x40FFFFFF)),
          ),
        ]),
      ),
    );
  }
}

/// Mini-lecteur vidéo (la vidéo continue pendant la navigation, comme sur YouTube).
class MiniVideoPlayer extends ConsumerWidget {
  const MiniVideoPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(videoProvider);
    final c = session.controller!;
    final t = session.teaching!;
    final video = ref.read(videoProvider.notifier);
    return GestureDetector(
      onTap: () => context.push('/video'),
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) < -200) context.push('/video');
      },
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: AppColors.chip,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 20, offset: const Offset(0, 6))],
        ),
        clipBehavior: Clip.antiAlias,
        child: ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: c,
          builder: (_, v, _) => Stack(children: [
            Row(children: [
              SizedBox(
                width: 114,
                height: 64,
                child: ColoredBox(
                  color: Colors.black,
                  child: v.isInitialized
                      ? FittedBox(fit: BoxFit.cover, clipBehavior: Clip.hardEdge, child: SizedBox(width: v.size.width, height: v.size.height, child: VideoPlayer(c)))
                      : const CupertinoActivityIndicator(color: Colors.white),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized),
                  Text(t.preacher.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.secondary),
                ]),
              ),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                onPressed: video.toggle,
                child: Icon(v.isPlaying ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill, color: Colors.white, size: 22,
                    semanticLabel: v.isPlaying ? 'Pause' : 'Lecture'),
              ),
              CupertinoButton(
                padding: const EdgeInsets.only(right: 10, left: 2),
                onPressed: video.close,
                child: const Icon(CupertinoIcons.xmark, color: Colors.white, size: 20, semanticLabel: 'Fermer la vidéo'),
              ),
            ]),
            Positioned(
              left: 0,
              bottom: 0,
              width: 114,
              child: ThinProgress(
                value: v.duration.inMilliseconds == 0 ? 0 : v.position.inMilliseconds / v.duration.inMilliseconds,
                height: 3,
                track: const Color(0x40FFFFFF),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
