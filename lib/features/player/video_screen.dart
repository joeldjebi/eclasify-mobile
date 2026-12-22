import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../common/film_widgets.dart' show AgeBadge;
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../shop/shop_linked_card.dart';
import '../../ui/spinner.dart';
import '../../core/api/catalog.dart';
import '../../core/api/counts.dart';
import '../../core/api/models.dart';
import '../../core/player/pip.dart';
import '../../core/player/playback_options.dart';
import '../../core/player/player_controller.dart';
import '../../core/player/sleep_timer.dart';
import '../../core/player/hls_playback.dart';
import '../../core/player/video_controller.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/motion.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import 'leave_player.dart';
import 'subtitles_ui.dart';
import 'audio_language_ui.dart';
import '../../core/player/subtitles.dart';
import 'playback_sheets.dart';
import '../servants/servant_widgets.dart' show ServantTag, reportServantTeaching, toggleServantFollow;
import '../../core/api/engagement_state.dart';
import '../../core/player/downloads.dart';
import '../common/teaching_actions.dart';
import '../common/teaching_tiles.dart' show PreacherAvatar, ChurchTag;
import '../comments/comments_sheet.dart';
import '../impact/impact_widgets.dart';
import '../impact/testify_prompt.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/language_badge.dart';
import 'youtube_player.dart';

/// Hauteur gardée pour « À suivre » sous les informations : en-tête (titre, lecture auto) et un épisode.
const _episodePanelMin = 160.0;

/// Lecteur vidéo, dans l'esprit de YouTube : commandes posées sur l'image (une touche les affiche,
/// elles s'effacent après 3 s), puis sous la vidéo le titre, le pasteur et son église, une rangée
/// d'actions (J'aime, Partager, Audio seul, Télécharger, Description…) ; « Semer » est épinglé à
/// côté de « Suivre » et la ligne « Commentaires » ouvre la feuille des commentaires.
///
/// La page ne défile pas : seule la liste des épisodes de la série défile, sous les informations
/// fixes ; celles-ci ne défilent que si elles dépassent leur zone (très grand texte, petit écran),
/// sans jamais être réduites. Sans série, la description s'ouvre dans une feuille. Glisser vers
/// le bas réduit le lecteur (la vidéo continue dans le mini-lecteur).
class VideoScreen extends ConsumerWidget {
  const VideoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final session = ref.watch(videoProvider);
    final t = session.teaching;
    if (t == null) {
      // Séance terminée ailleurs (épisode suivant en audio, fermeture depuis le mini-lecteur,
      // lien direct vers /video) : on referme l'écran (page précédente, ou l'accueil quand le
      // lecteur était seul dans la pile) au lieu d'un chargement sans fin
      leaveEmptyPlayer(context);
      return Scaffold(backgroundColor: c.background);
    }
    final episodes = t.series == null ? null : ref.watch(seriesProvider(t.series!.id)).value?.teachings;
    final hasEpisodes = episodes != null && episodes.length > 1;
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;

    final info = _VideoInfo(teaching: t);
    // Informations fixes, à leur taille réelle. Si la place manque (petit écran, très grand
    // texte, carte « Ce message vous a parlé ? » apparue pendant la lecture), elles défilent
    // dans leur zone : jamais réduites, ce qui déformait la page en cours de lecture.
    // Avec une série, « À suivre » garde au moins son en-tête et un épisode.
    final below = LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: hasEpisodes ? math.max(box.maxHeight * 0.62, box.maxHeight - _episodePanelMin) : box.maxHeight,
            ),
            child: SingleChildScrollView(key: const PageStorageKey('video-info'), child: info),
          ),
          if (hasEpisodes)
            Expanded(
              child: _EpisodePanel(current: t, episodes: episodes),
            ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: GestureDetector(
          // Glisser vers le bas : réduire (pas fermer)
          onVerticalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) > 500) reducePlayer(context);
          },
          child: landscape
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(flex: 3, child: _PlayerArea()),
                    Expanded(
                      flex: 2,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                        child: below,
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _PlayerArea(),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                        child: below,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Titre, métadonnées, pasteur + église et rangée d'actions (partie fixe sous la vidéo).
class _VideoInfo extends ConsumerWidget {
  const _VideoInfo({required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = teaching;
    final following = ref.watch(followedPreachersProvider).any((p) => p.id == t.preacher.id);
    final meta = [
      // « 1,2 k écoutes · il y a 3 j », comme les vues sur YouTube (rien quand il n'y en a pas encore)
      if (t.listenCount != null && t.listenCount! > 0) context.l10n.videoListens(t.listenCount!, formatCount(t.listenCount!)),
      formatAgo(t.publishedAt),
      ...t.themes.take(2).map((x) => x.name),
    ].where((s) => s.isNotEmpty).join(' · ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.headline.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              // Film, documentaire, drama : genre et âge conseillé
              if (t.isFilm) ...[
                const SizedBox(height: 4),
                Row(key: const ValueKey('video-film-meta'), children: [
                  Text(context.l10n.filmGenre(t.genre).toUpperCase(),
                      style: AppText.caption1.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.accentText)),
                  const SizedBox(width: 6),
                  if (t.ageRating == null || t.ageRating == 'ALL')
                    Text(context.l10n.filmAgeLong('ALL'), style: AppText.caption1.tint(c.secondaryLabel))
                  else
                    AgeBadge(rating: t.ageRating, onImage: false),
                ]),
              ],
              // Langue du message, si elle diffère de celle de l'interface
              if (ContentLanguageBadge.shows(t.language, context.l10n.localeName)) ...[
                const SizedBox(height: 4),
                Align(alignment: AlignmentDirectional.centerStart, child: ContentLanguageBadge(language: t.language, trailingGap: 0)),
              ],
              if (t.subtitles.isNotEmpty || t.dubbedTracks.isNotEmpty) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Wrap(spacing: 6, runSpacing: 4, children: [SubtitlesBadge(teaching: t), DubbedBadge(teaching: t)]),
                ),
              ],
              if (meta.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
              ],
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, box) {
                  // Pas la place pour « Faire un don » (paysage, petit écran, grand texte) : pastille ronde.
                  // Avatar + 80 pt de nom au moins + Suivre + Faire un don.
                  final follows = t.servant != null || t.preacher.id.isNotEmpty;
                  final narrow = box.maxWidth < 48 + 80 + (follows ? 8 + compactFollowWidth(context) : 0) + 8 + SeedPill.fullWidth(context);
                  return Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          button: true,
                          label: context.l10n.playerViewPastor(t.preacher.fullName),
                          excludeSemantics: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: t.servant != null
                                ? () => leavePlayerTo(context, () => context.openServant(t.servant!.pageKey), '/servants/${t.servant!.pageKey}')
                                : t.preacher.id.isEmpty
                                ? null
                                : () => leavePlayerTo(
                                    context,
                                    () => context.openPreacher(t.preacher.id),
                                    '/explore/preacher/${t.preacher.id}',
                                  ),
                            child: Row(
                              children: [
                                PreacherAvatar(person: t.preacher, size: 38),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.preacher.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w600),
                                      ),
                                      t.servant != null
                                          ? ServantTag(servant: t.servant!, style: AppText.caption1.tint(c.secondaryLabel))
                                          : ChurchTag(org: t.org, style: AppText.caption1.tint(c.secondaryLabel)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Suivre et Faire un don, épinglés à droite : toujours visibles, sans faire défiler les pilules
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.2,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (t.servant != null) ...[
                              const SizedBox(width: 8),
                              Consumer(builder: (context, ref, _) {
                                final sv = t.servant!;
                                final on = ref.watch(followedServantsProvider.select((l) => l.any((x) => x.id == sv.id)));
                                return FollowButton(key: const ValueKey('video-follow-servant'), compact: true, following: on, onPressed: () => toggleServantFollow(context, ref, sv));
                              }),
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
                            // Pas de semences sur la chaîne d'un serviteur
                            if (t.servant == null) ...[
                              const SizedBox(width: 8),
                              SeedPill(iconOnly: narrow, onPressed: () => context.push('/seed/${t.id}')),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _ActionPills(teaching: t),
        // Relance « Ce message vous a parlé ? » (une seule fois par message et par fidèle)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: TestimonyPromptCard(teaching: t),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: CommentsPreviewRow(teaching: t),
        ),
        // « Ce message a aidé N personnes » (ouvre les témoignages), masqué tant qu'il n'y en a pas
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: ImpactPreviewRow(teaching: t),
        ),
        if (t.servant != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Consumer(
                builder: (context, ref, _) => CupertinoButton(
                  key: const ValueKey('video-report-teaching'),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 36),
                  onPressed: () => reportServantTeaching(context, ref, t),
                  child: Text(context.l10n.servantReportTeaching, style: AppText.footnote.tint(c.secondaryLabel)),
                ),
              ),
            ),
          ),
        // « Le livre de ce message » : discret, seulement s'il y a un produit lié
        ShopLinkedCard(teachingId: t.id, padding: const EdgeInsets.fromLTRB(16, 6, 16, 0)),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Description et références dans une feuille (au lieu d'un bloc qui allongerait la page).
Future<void> showDescriptionSheet(BuildContext context, Teaching t) => showAppSheet<void>(
  context,
  Builder(
    builder: (sheet) {
      final c = sheet.colors;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.6),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.videoDescription, style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(t.title, style: AppText.subheadlineEmphasized),
              if (t.bibleReferences.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final v in t.bibleReferences)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: ShapeDecoration(color: c.accentSoft, shape: const StadiumBorder()),
                        child: Text(v, style: AppText.footnoteEmphasized.tint(c.accentText).tabular),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Text(
                (t.description ?? '').isEmpty ? context.l10n.videoNoDescription : t.description!,
                style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.5),
              ),
              const SizedBox(height: 12),
              Text(
                [t.preacher.fullName, t.branchName, t.org.name].where((s) => s.isNotEmpty).join(' · '),
                style: AppText.footnote.tint(c.tertiaryLabel),
              ),
            ],
          ),
        ),
      );
    },
  ),
);

/// Lance un épisode depuis le lecteur vidéo : une vidéo reste dans ce lecteur,
/// un audio referme la vidéo et ouvre le lecteur audio.
void _playEpisode(BuildContext context, WidgetRef ref, Teaching t) {
  final video = ref.read(videoProvider.notifier);
  if (t.isVideo) {
    video.open(t);
    return;
  }
  final player = ref.read(playerProvider.notifier);
  final router = GoRouter.of(context);
  video.close();
  player.play(t);
  if (router.canPop()) {
    router.pop();
    router.push('/player');
  } else {
    // Lecteur vidéo ouvert depuis un lien (seul dans la pile) : le lecteur audio le remplace
    router.pushReplacement('/player');
  }
}

/// Zone de l'image (16:9) : vidéo et ses commandes, panneau « Audio seul », chargement ou erreur.
/// En paysage (hors plein écran), elle reste à 60 % de la hauteur pour laisser voir la suite.
class _PlayerArea extends ConsumerWidget {
  const _PlayerArea();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(videoProvider);
    final c = session.controller;
    final youtube = session.teaching?.isYoutube ?? false;
    final Widget child;
    if (youtube) {
      // Vidéo YouTube : lecteur YouTube intégré (ses propres commandes) ; seul « réduire » par-dessus
      child = Stack(
        fit: StackFit.expand,
        children: [
          ref.watch(youtubePlayerBuilderProvider)(session.teaching!),
          Align(
            alignment: Alignment.topLeft,
            child: _OverlayButton(icon: CupertinoIcons.chevron_down, label: context.l10n.playerCollapse, onTap: () => reducePlayer(context)),
          ),
        ],
      );
    } else if (session.error != null) {
      child = Stack(
        fit: StackFit.expand,
        children: [
          ErrorView(error: session.error!),
          const _AreaTopBar(),
        ],
      );
    } else if (session.audioOnly) {
      child = const _AudioOnlyPanel();
    } else if (c != null && ref.watch(pipModeProvider) == PipMode.floating) {
      // Vidéo détachée dans la fenêtre flottante du système
      child = Semantics(
        label: context.l10n.videoPipActive,
        child: ExcludeSemantics(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(CupertinoIcons.rectangle_on_rectangle, color: AppColors.onMedia, size: 28),
              const SizedBox(height: 8),
              Text(context.l10n.videoPipActive, style: AppText.subheadline.copyWith(color: AppColors.onMedia)),
            ],
          ),
        ),
      );
    } else if (c == null) {
      // Affiche de la vidéo (pochette 16:9) pendant le chargement
      child = Stack(
        fit: StackFit.expand,
        children: [
          if (session.teaching != null) VideoPoster(teaching: session.teaching!),
          const LoadingView(),
          const _AreaTopBar(),
        ],
      );
    } else {
      child = VideoControls(controller: c);
    }
    final maxHeight = MediaQuery.sizeOf(context).height * 0.6;
    return ColoredBox(
      color: AppColors.videoBackground,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxHeight * 16 / 9),
          child: AspectRatio(aspectRatio: 16 / 9, child: child),
        ),
      ),
    );
  }
}

/// Affiche d'une vidéo avant sa première image : pochette 16:9 (ou carrée sur fond coloré).
class VideoPoster extends StatelessWidget {
  const VideoPoster({super.key, required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.videoPosterOf(teaching.title),
    image: true,
    excludeSemantics: true,
    child: Opacity(
      opacity: 0.85,
      child: WideCover(seed: teaching.id, imageUrl: teaching.coverWideUrl, squareUrl: teaching.coverUrl, radius: 0),
    ),
  );
}

/// Barre du haut minimale (chargement, erreur) : réduire le lecteur, réglages.
class _AreaTopBar extends StatelessWidget {
  const _AreaTopBar();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: Row(
      children: [
        _OverlayButton(icon: CupertinoIcons.chevron_down, label: context.l10n.playerCollapse, onTap: () => reducePlayer(context)),
        const Spacer(),
        _OverlayButton(icon: CupertinoIcons.gear_alt, label: context.l10n.videoSettings, onTap: () => showPlaybackSettings(context, isVideo: true)),
        const _CloseOverlayButton(),
      ],
    ),
  );
}

/// Image et commandes de la vidéo, posées dessus comme sur YouTube.
///
/// Une touche affiche ou masque les commandes (elles s'effacent après 3 s pendant la lecture) ;
/// une double-touche à gauche recule, à droite avance (durées réglées dans les options).
/// Haut : réduire, (titre en plein écran), vitesse si ≠ 1×, verrou d'orientation (plein écran), réglages.
/// Centre : précédent, recul, lecture, avance, suivant. Bas : temps, plein écran, barre de lecture.
class VideoControls extends ConsumerStatefulWidget {
  const VideoControls({super.key, required this.controller, this.fullscreen = false});
  final VideoPlayerController controller;
  final bool fullscreen;

  @override
  ConsumerState<VideoControls> createState() => _VideoControlsState();
}

class _VideoControlsState extends ConsumerState<VideoControls> {
  bool _visible = true;
  Timer? _hide;

  /// Position choisie pendant qu'on fait glisser la barre (fraction), sinon null.
  double? _scrub;

  /// Retour visuel d'une double-touche : -1 recul, +1 avance, 0 aucun.
  int _flashSide = 0;
  int _lastFlashSide = -1;
  int _flashSeconds = 0;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    _scheduleHide();
  }

  @override
  void dispose() {
    _hide?.cancel();
    _flashTimer?.cancel();
    super.dispose();
  }

  void _scheduleHide() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 3), () {
      if (mounted && widget.controller.value.isPlaying && _scrub == null) setState(() => _visible = false);
    });
  }

  void _toggleVisible() {
    setState(() => _visible = !_visible);
    if (_visible) _scheduleHide();
  }

  /// Action d'une commande : garde les commandes affichées 3 s de plus.
  void _act(VoidCallback action) {
    action();
    _scheduleHide();
  }

  void _doubleTap(int side) {
    final o = ref.read(playbackOptionsProvider);
    final video = ref.read(videoProvider.notifier);
    side < 0 ? video.skipBackward() : video.skipForward();
    _flashTimer?.cancel();
    setState(() {
      // Plusieurs double-touches de suite s'additionnent, comme sur YouTube
      _flashSeconds = (_flashSide == side ? _flashSeconds : 0) + (side < 0 ? o.skipBack : o.skipForward);
      _flashSide = side;
      _lastFlashSide = side;
    });
    _flashTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _flashSide = 0);
    });
  }

  void _toggleFullscreen() {
    final c = widget.controller;
    if (widget.fullscreen) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(
        context,
        rootNavigator: true,
      ).push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => _FullscreenVideo(controller: c), opaque: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final fullscreen = widget.fullscreen;
    final video = ref.read(videoProvider.notifier);
    final options = ref.watch(playbackOptionsProvider);
    final t = ref.watch(videoProvider.select((s) => s.teaching));
    final seriesId = t?.series?.id;
    final episodes = seriesId == null ? null : ref.watch(seriesProvider(seriesId)).value?.teachings;
    final previous = episodes == null || t == null ? null : neighborInSeries(episodes, t.id, -1);
    final next = episodes == null || t == null ? null : neighborInSeries(episodes, t.id, 1);
    final lock = _OrientationLock.of(context);
    // Image dans l'image : bouton seulement si l'appareil la gère (et pas déjà en cours)
    final pipAvailable = (ref.watch(pipSupportedProvider).value ?? false) && ref.watch(pipModeProvider) == PipMode.off;

    return ColoredBox(
      color: AppColors.videoBackground,
      // Commandes posées sur l'image : texte blanc, taille bornée à 1,3× pour tenir dans le cadre 16:9
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: AppColors.onMedia),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: c,
            builder: (context, v, _) {
              final duration = v.duration;
              final shown = _scrub == null ? v.position : duration * _scrub!;
              final buffered = v.buffered.fold<Duration>(Duration.zero, (m, r) => r.end > m ? r.end : m);
              final waiting = v.isBuffering && !v.isPlaying || !v.isInitialized;

              final topBar = Row(
                children: [
                  _OverlayButton(
                    icon: CupertinoIcons.chevron_down,
                    label: fullscreen ? context.l10n.videoExitFullscreen : context.l10n.playerCollapse,
                    onTap: fullscreen ? () => Navigator.of(context).pop() : () => reducePlayer(context),
                  ),
                  if (fullscreen)
                    Expanded(
                      child: Text(t?.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                    )
                  else
                    const Spacer(),
                  if (options.speed != 1.0) _SpeedBadge(speed: options.speed, onTap: () => _act(() => showSpeedSheet(context))),
                  if (pipAvailable)
                    _OverlayButton(
                      key: const ValueKey('pip-button'),
                      icon: CupertinoIcons.rectangle_on_rectangle,
                      label: context.l10n.videoPip,
                      onTap: () => _act(() => video.startPip()),
                    ),
                  if (t != null && t.subtitles.isNotEmpty)
                    _OverlayButton(
                      key: const ValueKey('subtitles-button'),
                      icon: CupertinoIcons.captions_bubble,
                      label: context.l10n.subtitlesTitle,
                      color: subtitleLanguageFor(ref, t) != null ? AppColors.mediaAccent : AppColors.onMedia,
                      onTap: () => _act(() => showSubtitlesSheet(context, ref, t)),
                    ),
                  if (t != null && hasAudioChoice(ref, t))
                    _OverlayButton(
                      key: const ValueKey('audio-language-button'),
                      icon: CupertinoIcons.globe,
                      label: context.l10n.audioLanguageTitle,
                      onTap: () => _act(() => showAudioLanguageSheet(context, ref, t)),
                    ),
                  if (fullscreen && lock != null)
                    _OverlayButton(
                      icon: lock.locked ? CupertinoIcons.lock_rotation : CupertinoIcons.lock_rotation_open,
                      label: lock.locked ? context.l10n.videoUnlockOrientation : context.l10n.videoLockOrientation,
                      color: lock.locked ? AppColors.mediaAccent : AppColors.onMedia,
                      onTap: () => _act(lock.toggle),
                    ),
                  _OverlayButton(
                    icon: CupertinoIcons.gear_alt,
                    label: context.l10n.videoSettings,
                    onTap: () => _act(
                      () => showPlaybackSettings(
                        context,
                        isVideo: true,
                        onClose: fullscreen ? null : () => closePlayer(context, ref),
                      ),
                    ),
                  ),
                  if (!fullscreen) const _CloseOverlayButton(),
                ],
              );

              final gap = SizedBox(width: fullscreen ? 36 : 14);
              final center = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (episodes != null) ...[
                    _OverlayButton(
                      icon: CupertinoIcons.backward_end_fill,
                      label: context.l10n.playerPreviousEpisode,
                      size: 22,
                      onTap: previous == null ? null : () => _act(() => video.skipToNeighbor(-1)),
                    ),
                    gap,
                  ],
                  _OverlayButton(
                    icon: skipBackIcon(options.skipBack),
                    label: context.l10n.playerSkipBack(options.skipBack),
                    size: 28,
                    onTap: () => _act(video.skipBackward),
                  ),
                  gap,
                  _PlayButton(
                    playing: v.isPlaying,
                    completed: v.isCompleted,
                    waiting: waiting,
                    size: fullscreen ? 64 : 56,
                    onTap: () => _act(video.toggle),
                  ),
                  gap,
                  _OverlayButton(
                    icon: skipForwardIcon(options.skipForward),
                    label: context.l10n.playerSkipForward(options.skipForward),
                    size: 28,
                    onTap: () => _act(video.skipForward),
                  ),
                  if (episodes != null) ...[
                    gap,
                    _OverlayButton(
                      icon: CupertinoIcons.forward_end_fill,
                      label: context.l10n.playerNextEpisode,
                      size: 22,
                      onTap: next == null ? null : () => _act(() => video.skipToNeighbor(1)),
                    ),
                  ],
                ],
              );

              final bottom = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      SizedBox(width: fullscreen ? 8 : 4),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: formatClock(shown), style: AppText.caption1Emphasized.tabular),
                            TextSpan(
                              text: ' / ${formatClock(duration)}',
                              style: AppText.caption1.tabular.copyWith(color: AppColors.onMediaSecondary),
                            ),
                          ],
                        ),
                        maxLines: 1,
                      ),
                      const Spacer(),
                      _OverlayButton(
                        icon: fullscreen ? CupertinoIcons.fullscreen_exit : CupertinoIcons.fullscreen,
                        label: fullscreen ? context.l10n.videoExitFullscreen : context.l10n.videoFullscreen,
                        size: 20,
                        onTap: _toggleFullscreen,
                      ),
                    ],
                  ),
                  _SeekBar(
                    position: v.position,
                    duration: duration,
                    buffered: buffered,
                    scrub: _scrub,
                    onScrub: (f) {
                      _hide?.cancel();
                      setState(() => _scrub = f);
                    },
                    onSeek: (f) {
                      setState(() => _scrub = null);
                      _act(() => ref.read(videoProvider.notifier).seekTo(duration * f));
                    },
                  ),
                ],
              );

              return Stack(
                fit: StackFit.expand,
                children: [
                  if (v.isInitialized)
                    Center(
                      child: AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(c)),
                    )
                  else if (t != null)
                    VideoPoster(teaching: t),
                  // Sous-titres : ligne au-dessus des commandes quand elles sont visibles
                  // (petit lecteur : masquée pendant que les commandes couvrent l'image, faute de place)
                  // (toujours présent dans la pile : insérer un enfant plus tard réinitialiserait les suivants)
                  if (t != null && v.isInitialized)
                    SubtitleOverlay(teaching: t, position: v.position, show: !_visible || fullscreen, bottom: _visible ? 100 : 28, large: fullscreen)
                  else
                    const SizedBox.shrink(),
                  // Zones de touche : gauche / droite (touche : commandes ; double-touche : saut)
                  Row(
                    children: [
                      for (final side in [-1, 1])
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _toggleVisible,
                            onDoubleTap: () => _doubleTap(side),
                          ),
                        ),
                    ],
                  ),
                  // Vague de la double-touche, côté gauche ou droit, avec « −15 s »
                  IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _flashSide == 0 ? 0 : 1,
                      duration: AppMotion.fade(context, AppMotion.fast),
                      child: _SeekRipple(side: _lastFlashSide, seconds: _flashSeconds),
                    ),
                  ),
                  IgnorePointer(
                    ignoring: !_visible,
                    child: AnimatedOpacity(
                      opacity: _visible ? 1 : 0,
                      duration: AppMotion.fade(context, AppMotion.normal),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: AppColors.mediaGradient,
                                  stops: [0, 0.3, 0.65, 1],
                                ),
                              ),
                            ),
                          ),
                          SafeArea(
                            top: fullscreen,
                            bottom: fullscreen,
                            left: fullscreen,
                            right: fullscreen,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(fullscreen ? 8 : 0, fullscreen ? 4 : 0, fullscreen ? 8 : 0, fullscreen ? 8 : 0),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Align(alignment: Alignment.topCenter, child: topBar),
                                  Center(child: center),
                                  Align(alignment: Alignment.bottomCenter, child: bottom),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Commandes masquées : fine barre de progression au bas de l'image (pas en plein écran)
                  if (!_visible && !fullscreen)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        child: ThinProgress(
                          value: duration.inMilliseconds == 0 ? 0 : (v.position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0),
                          height: 2,
                          track: AppColors.mediaTrackFaint,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// « Fermer » sur l'image : arrête la vidéo (position gardée) et ferme le lecteur.
class _CloseOverlayButton extends ConsumerWidget {
  const _CloseOverlayButton();
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _OverlayButton(icon: CupertinoIcons.xmark, label: context.l10n.playerStop, onTap: () => closePlayer(context, ref));
}

/// Bouton icône posé sur l'image (44 pt de zone de touche au moins), ombré pour rester lisible.
class _OverlayButton extends StatelessWidget {
  const _OverlayButton({super.key, required this.icon, required this.label, required this.onTap, this.size = 24, this.color = AppColors.onMedia});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size(44, 44),
    onPressed: onTap,
    child: Icon(
      icon,
      size: size,
      color: onTap == null ? AppColors.onMedia.withValues(alpha: 0.3) : color,
      semanticLabel: label,
      shadows: const [Shadow(color: AppColors.mediaIconShadow, blurRadius: 8)],
    ),
  );
}

/// Grand bouton lecture / pause au centre de l'image (« Revoir » à la fin).
class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.playing, required this.completed, required this.waiting, required this.onTap, this.size = 56});
  final bool playing;
  final bool completed;
  final bool waiting;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final label = completed ? context.l10n.playerReplay : (playing ? context.l10n.playerPause : context.l10n.playerPlay);
    final icon = completed ? CupertinoIcons.arrow_counterclockwise : (playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: Size(size, size),
        onPressed: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(color: AppColors.mediaScrimLight, shape: BoxShape.circle),
          child: waiting
              ? const AppSpinner(color: AppColors.onMedia, radius: 14)
              : Icon(icon, size: size * 0.55, color: AppColors.onMedia),
        ),
      ),
    );
  }
}

/// Pastille de vitesse (quand elle n'est pas 1×) : une touche ouvre la feuille de vitesse.
class _SpeedBadge extends StatelessWidget {
  const _SpeedBadge({required this.speed, required this.onTap});
  final double speed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: context.l10n.playerSpeedSemantics(PlaybackSpeed.label(speed)),
    excludeSemantics: true,
    child: CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      minimumSize: const Size(44, 44),
      onPressed: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: AppColors.mediaScrim, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Text(PlaybackSpeed.label(speed), maxLines: 1, style: AppText.caption1Emphasized.tint(AppColors.mediaAccent).tabular),
      ),
    ),
  );
}

/// Barre de lecture bleue : partie lue, partie chargée, pastille ; touche ou glissement pour se déplacer.
class _SeekBar extends StatelessWidget {
  const _SeekBar({
    required this.position,
    required this.duration,
    required this.buffered,
    required this.scrub,
    required this.onScrub,
    required this.onSeek,
  });
  final Duration position;
  final Duration duration;
  final Duration buffered;
  final double? scrub;
  final ValueChanged<double> onScrub;
  final ValueChanged<double> onSeek;

  double _fraction(Duration d) => duration.inMilliseconds == 0 ? 0 : (d.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      double at(Offset p) => box.maxWidth == 0 ? 0 : (p.dx / box.maxWidth).clamp(0.0, 1.0);
      final played = scrub ?? _fraction(position);
      return Semantics(
        slider: true,
        label: context.l10n.videoPosition,
        value: context.l10n.videoPositionValue(formatClock(duration * played), formatClock(duration)),
        increasedValue: formatClock(duration * (played + 0.05).clamp(0.0, 1.0)),
        decreasedValue: formatClock(duration * (played - 0.05).clamp(0.0, 1.0)),
        onIncrease: () => onSeek((played + 0.05).clamp(0.0, 1.0)),
        onDecrease: () => onSeek((played - 0.05).clamp(0.0, 1.0)),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) => onScrub(at(d.localPosition)),
          onHorizontalDragUpdate: (d) => onScrub(at(d.localPosition)),
          onHorizontalDragEnd: (_) => onSeek(scrub ?? played),
          onTapUp: (d) => onSeek(at(d.localPosition)),
          child: SizedBox(
            height: 24,
            width: double.infinity,
            child: CustomPaint(
              painter: _SeekPainter(played: played, buffered: _fraction(buffered), dragging: scrub != null),
            ),
          ),
        ),
      );
    },
  );
}

class _SeekPainter extends CustomPainter {
  _SeekPainter({required this.played, required this.buffered, required this.dragging});
  final double played;
  final double buffered;
  final bool dragging;

  @override
  void paint(Canvas canvas, Size size) {
    final h = dragging ? 5.0 : 3.0;
    final y = size.height / 2;
    final radius = Radius.circular(h / 2);
    RRect bar(double to) => RRect.fromLTRBR(0, y - h / 2, size.width * to, y + h / 2, radius);
    canvas
      ..drawRRect(bar(1), Paint()..color = AppColors.mediaTrack)
      ..drawRRect(bar(buffered), Paint()..color = AppColors.mediaBuffer)
      ..drawRRect(bar(played), Paint()..color = AppColors.mediaAccent)
      ..drawCircle(Offset(size.width * played, y), dragging ? 9 : 6.5, Paint()..color = AppColors.mediaAccent);
  }

  @override
  bool shouldRepaint(_SeekPainter old) => old.played != played || old.buffered != buffered || old.dragging != dragging;
}

/// Vague de la double-touche : demi-ellipse claire sur le côté touché, flèches et « −15 s ».
class _SeekRipple extends StatelessWidget {
  const _SeekRipple({required this.side, required this.seconds});
  final int side;
  final int seconds;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth * 0.4;
      final curve = Radius.elliptical(w * 0.5, box.maxHeight / 2);
      final left = side < 0;
      return Align(
        alignment: left ? Alignment.centerLeft : Alignment.centerRight,
        child: Container(
          width: w,
          height: box.maxHeight,
          decoration: BoxDecoration(
            color: AppColors.mediaRipple,
            borderRadius: left
                ? BorderRadius.only(topRight: curve, bottomRight: curve)
                : BorderRadius.only(topLeft: curve, bottomLeft: curve),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(left ? CupertinoIcons.backward_fill : CupertinoIcons.forward_fill, size: 22, color: AppColors.onMedia),
              const SizedBox(height: 4),
              Text('${left ? '−' : '+'}$seconds s', maxLines: 1, style: AppText.footnoteEmphasized.tabular),
            ],
          ),
        ),
      );
    },
  );
}

/// Rangée d'actions sous la vidéo, qui défile horizontalement comme celle de YouTube :
/// icônes et compteurs (J'aime, partages, téléchargements), sans libellés.
/// (« Semer » n'y est pas : il est épinglé à côté de « Suivre », toujours visible.)
class _ActionPills extends ConsumerWidget {
  const _ActionPills({required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = teaching;
    final audioOnly = ref.watch(videoProvider.select((s) => s.audioOnly));
    final sleep = ref.watch(sleepTimerProvider);
    final like = ref.watch(likesProvider.select((m) => m[t.id]));
    final liked = like?.liked ?? t.likedByMe;
    final likes = like?.count ?? t.likeCount;
    final downloaded = ref.watch(downloadsProvider).containsKey(t.id);
    final shares = watchShareCount(ref, t);
    final downloads = watchDownloadCount(ref, t);
    // Icônes seules (plus de libellés) : le nombre suit l'icône ; les mots restent pour VoiceOver
    final pills = <Widget>[
      // « Témoigner » : visible avec son mot, pas seulement une icône
      PlayerActionPill(
        key: const ValueKey('pill-testify'),
        icon: testifyIcon,
        label: context.l10n.testifyAction,
        semanticLabel: context.l10n.testifyActionLabel,
        onPressed: () => openTestimony(context, ref, t),
      ),
      PlayerActionPill(
        key: const ValueKey('pill-like'),
        icon: liked ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
        count: likes,
        semanticLabel: actionCountLabel(liked ? context.l10n.playerUnlike : context.l10n.playerLike, likes, context.l10n.playerLikeOne, context.l10n.playerLikeMany),
        active: liked,
        onPressed: () => toggleLike(context, ref, t),
      ),
      PlayerActionPill(
        key: const ValueKey('pill-share'),
        icon: CupertinoIcons.square_arrow_up,
        count: shares,
        semanticLabel: actionCountLabel(context.l10n.commonShare, shares, context.l10n.playerShareOne, context.l10n.playerShareMany),
        onPressed: () => shareTeaching(context, ref, t),
      ),
      if (!t.isYoutube)
        PlayerActionPill(
          key: const ValueKey('pill-audio'),
          icon: CupertinoIcons.headphones,
          semanticLabel: audioOnly ? context.l10n.videoAudioOnlyOnBack : context.l10n.videoListenAudioOnly,
          active: audioOnly,
          onPressed: () {
            if (!audioOnly && !t.hasAudioTrack) {
              showToast(context, context.l10n.videoNoAudioTrack);
              return;
            }
            ref.read(videoProvider.notifier).setAudioOnly(!audioOnly);
          },
        ),
      if (downloadSourceFor(t) != null)
        PlayerActionPill(
          key: const ValueKey('pill-download'),
          icon: downloaded ? CupertinoIcons.checkmark_circle : CupertinoIcons.arrow_down_circle,
          count: downloads,
          semanticLabel: actionCountLabel(
              downloaded ? context.l10n.playerDownloadedOffline : context.l10n.playerDownload, downloads, context.l10n.playerDownloadOne, context.l10n.playerDownloadMany),
          active: downloaded,
          onPressed: () => downloadTeaching(context, ref, t),
        ),
      if ((t.description ?? '').isNotEmpty || t.bibleReferences.isNotEmpty)
        PlayerActionPill(
          key: const ValueKey('pill-description'),
          icon: CupertinoIcons.text_alignleft,
          semanticLabel: context.l10n.videoDescription,
          onPressed: () => showDescriptionSheet(context, t),
        ),
      if (sleep.active)
        SleepCountdown(
          builder: (left) => PlayerActionPill(
            icon: CupertinoIcons.moon_fill,
            label: left == null ? null : formatClock(left),
            semanticLabel: context.l10n.playerSleepSemantics(sleepLabel(sleep, left)),
            active: true,
            onPressed: () => showSleepSheet(context, ref),
          ),
        )
      else
        PlayerActionPill(
          icon: CupertinoIcons.moon,
          semanticLabel: context.l10n.videoSleepTimer,
          onPressed: () => showSleepSheet(context, ref),
        ),
    ];
    return SingleChildScrollView(
      // Clé propre : sans elle, la rangée reprendrait la position mémorisée d'une autre liste
      key: const PageStorageKey('video-actions'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [for (final p in pills) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: p)],
      ),
    );
  }
}

/// « Audio seul » à la place de l'image, avec ses commandes et la barre du haut.
class _AudioOnlyPanel extends ConsumerWidget {
  const _AudioOnlyPanel();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(playerProvider);
    final player = ref.read(playerProvider.notifier);
    final options = ref.watch(playbackOptionsProvider);
    return DefaultTextStyle.merge(
      style: const TextStyle(color: AppColors.onMedia),
      child: ColoredBox(
        color: AppPalette.dark.secondaryBackground,
        // Le panneau garde un format 16:9 : son texte reste compact même avec un très grand texte
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 40, 20, 8),
                child: Row(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(color: AppPalette.dark.accentSoft, borderRadius: BorderRadius.circular(AppRadius.sm)),
                      child: Icon(CupertinoIcons.headphones, color: AppPalette.dark.accent, size: 34),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.l10n.videoAudioOnly, maxLines: 1, style: AppText.callout.copyWith(fontWeight: FontWeight.w600)),
                          Text(
                            context.l10n.videoAudioOnlyHint,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption1.tint(AppColors.onMediaSecondary),
                          ),
                          Row(
                            children: [
                              _OverlayButton(
                                icon: skipBackIcon(options.skipBack),
                                label: context.l10n.playerSkipBack(options.skipBack),
                                size: 22,
                                onTap: player.skipBackward,
                              ),
                              _OverlayButton(
                                icon: now.playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
                                label: now.playing ? context.l10n.playerPause : context.l10n.playerPlay,
                                size: 26,
                                onTap: player.toggle,
                              ),
                              _OverlayButton(
                                icon: skipForwardIcon(options.skipForward),
                                label: context.l10n.playerSkipForward(options.skipForward),
                                size: 22,
                                onTap: player.skipForward,
                              ),
                            ],
                          ),
                          ThinProgress(value: now.progress, color: AppColors.mediaAccent, track: AppColors.mediaTrack),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const _AreaTopBar(),
            ],
          ),
        ),
      ),
    );
  }
}

/// « Épisodes de la série » (comme « À suivre » sur YouTube) : en-tête épinglé (lecture
/// automatique), puis la liste des épisodes — seule partie de la page qui défile.
class _EpisodePanel extends ConsumerWidget {
  const _EpisodePanel({required this.current, required this.episodes});
  final Teaching current;
  final List<Teaching> episodes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final summary = current.series!;
    final autoplay = ref.watch(playbackOptionsProvider.select((o) => o.autoplayNext));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Hairline(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => leavePlayerTo(context, () => context.openSeries(summary.id), '/explore/series/${summary.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.videoUpNext,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.headline.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          context.l10n.videoSeriesEpisodes(summary.title, episodes.length),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption1.tint(c.secondaryLabel),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              MergeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(context.l10n.videoAutoplayShort, maxLines: 1, style: AppText.caption1Emphasized.tint(c.secondaryLabel)),
                    const SizedBox(width: 6),
                    CupertinoSwitch(
                      value: autoplay,
                      activeTrackColor: c.accent,
                      onChanged: ref.read(playbackOptionsProvider.notifier).setAutoplayNext,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            key: const PageStorageKey('video-episodes'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: episodes.length,
            itemBuilder: (context, i) {
              final t = episodes[i];
              return _EpisodeRow(
                teaching: t,
                current: t.id == current.id,
                onTap: t.id == current.id ? null : () => _playEpisode(context, ref, t),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({required this.teaching, required this.current, this.onTap});
  final Teaching teaching;
  final bool current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = teaching;
    final meta = [if (t.episodeNumber != null) context.l10n.playerEpisodeNumber(t.episodeNumber!), t.isVideo ? context.l10n.playerVideo : context.l10n.playerAudio].join(' · ');
    return Semantics(
      button: onTap != null,
      selected: current,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.xs),
                child: Container(
                  width: 112,
                  height: 63,
                  color: AppColors.coverFor(t.id),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      WideCover(seed: t.id, imageUrl: t.coverWideUrl, squareUrl: t.coverUrl, radius: 0),
                      if (current)
                        ColoredBox(
                          color: AppColors.mediaScrim,
                          child: Icon(CupertinoIcons.play_fill, color: context.colors.accentText, size: 22),
                        ),
                      if ((t.durationSec ?? 0) > 0)
                        Align(
                          alignment: Alignment.bottomRight,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: DurationBadge(seconds: t.durationSec, isVideo: t.isVideo, showKind: false),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: current ? AppText.subheadlineEmphasized.tint(context.colors.accentText) : AppText.subheadlineEmphasized,
                    ),
                    Text(
                      current ? context.l10n.playerCurrentMeta(meta) : meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption1.tint(context.colors.secondaryLabel),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Verrouillage de l'orientation transmis aux commandes du plein écran.
class _OrientationLock extends InheritedWidget {
  const _OrientationLock({required this.locked, required this.toggle, required super.child});
  final bool locked;
  final VoidCallback toggle;

  static _OrientationLock? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_OrientationLock>();

  @override
  bool updateShouldNotify(_OrientationLock old) => old.locked != locked;
}

/// Plein écran. Orientation verrouillée par défaut en paysage ; déverrouillée, l'image suit
/// la rotation du téléphone (portrait compris) ; re-verrouillée, elle garde l'orientation du moment.
class _FullscreenVideo extends StatefulWidget {
  const _FullscreenVideo({required this.controller});
  final VideoPlayerController controller;
  @override
  State<_FullscreenVideo> createState() => _FullscreenVideoState();
}

class _FullscreenVideoState extends State<_FullscreenVideo> {
  static const _landscape = [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight];
  bool _locked = true;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(_landscape);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _toggleLock() {
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    setState(() => _locked = !_locked);
    SystemChrome.setPreferredOrientations(
      _locked ? (portrait ? const [DeviceOrientation.portraitUp] : _landscape) : DeviceOrientation.values,
    );
    showToast(context, _locked ? context.l10n.videoOrientationLocked : context.l10n.videoOrientationFollows);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.videoBackground,
    body: _OrientationLock(
      locked: _locked,
      toggle: _toggleLock,
      child: VideoControls(controller: widget.controller, fullscreen: true),
    ),
  );
}
