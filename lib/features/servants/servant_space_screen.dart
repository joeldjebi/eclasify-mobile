import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/friendly_errors.dart';
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_channel_models.dart';
import '../../core/servants/servant_models.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../../ui/async_fade.dart';
import '../prayer/prayer_widgets.dart' show PrayerListSkeleton;
import 'servant_teaching_tools.dart';
import 'servant_widgets.dart';

/// Racine du 5ᵉ onglet « Mon espace » : ma carte (page publique, modifier le profil), mes chiffres,
/// Publier, mes messages, séries et podcasts ; bandeau avec le motif et la réactivation si suspendu.
class ServantSpaceScreen extends ConsumerWidget {
  const ServantSpaceScreen({super.key});

  /// Numéro de l'onglet dans la barre du bas.
  static const tabIndex = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final profile = ref.watch(servantProfileProvider);
    final p = profile.value;
    if (p != null) return _SpaceBody(profile: p);
    return FixedHeaderPage(
      largeTitle: l10n.servantSpaceTitle,
      body: PinnedScrollBody(
        storageKey: 'space-wait',
        reselectTab: tabIndex,
        onRefresh: () => ref.read(servantProfileProvider.notifier).reload(),
        slivers: [
          SliverToBoxAdapter(
            child: profile.hasError
                ? ErrorView(error: profile.error!, onRetry: () => ref.invalidate(servantProfileProvider))
                : const PrayerListSkeleton(count: 1),
          ),
        ],
      ),
    );
  }
}

class _SpaceBody extends ConsumerStatefulWidget {
  const _SpaceBody({required this.profile});
  final ServantProfile profile;

  @override
  ConsumerState<_SpaceBody> createState() => _SpaceBodyState();
}

class _SpaceBodyState extends ConsumerState<_SpaceBody> {
  bool _asking = false;
  String _tab = 'messages';
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  /// Tant qu'un message est en traitement, on recharge la liste de temps en temps.
  void _syncPolling(bool processing) {
    if (processing && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 8), (_) {
        if (mounted) ref.invalidate(servantMyTeachingsProvider);
      });
    } else if (!processing && _poll != null) {
      _poll!.cancel();
      _poll = null;
    }
  }

  Future<void> _reactivate() async {
    final l10n = context.l10n;
    setState(() => _asking = true);
    final router = GoRouter.of(context);
    try {
      await ref.read(servantProfileProvider.notifier).requestReactivation();
      if (!mounted) return;
      showBanner(context, l10n.servantReactivated, kind: BannerKind.success);
      // Le profil repasse en vérification : l'onglet disparaît, le suivi prend le relais
      router.push('/servant-status');
    } catch (e) {
      if (!mounted) return;
      setState(() => _asking = false);
      showBanner(context, friendlyMessage(e));
    }
  }

  Future<void> _teachingActions(ServantTeaching t, bool canWrite) => showServantTeachingActions(context, ref, t, canWrite: canWrite);

  /// Nouvelle série ou nouveau podcast : le parcours en plusieurs épisodes.
  Future<void> _newSeries(String type) async {
    await context.push('/servant-series?type=$type');
    if (mounted) refreshServantSpace(ref);
  }

  /// Compléter une série (ou reprendre ses brouillons) : on arrive directement aux épisodes.
  Future<void> _addEpisodes(ServantSeries sr) async {
    await context.push('/servant-series?series=${sr.id}');
    if (mounted) refreshServantSpace(ref);
  }

  /// Page de la série : ses épisodes, leurs actions, modifier ou supprimer la série.
  Future<void> _openSeries(ServantSeries sr) async {
    await context.push('/servant-shelf/${sr.id}');
    if (mounted) refreshServantSpace(ref);
  }

  Future<void> _publishMessage() async {
    await context.push('/servant-publish');
    if (mounted) refreshServantSpace(ref);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final p = widget.profile;
    final suspended = p.suspended;
    final channel = ref.watch(servantChannelProvider);
    final ch = channel.value;
    final teachings = ref.watch(servantMyTeachingsProvider);
    final seriesAll = ref.watch(servantMySeriesProvider);
    final canWrite = ch?.canPublish ?? false;
    final items = teachings.value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncPolling(items?.any((t) => t.visibility == ServantVisibility.processing) ?? false);
    });
    final stats = ch?.stats ?? ServantChannelStats(followers: p.followers);
    // En-tête fixe : bandeau éventuel, ma carte et mes chiffres ; puis les onglets, fixes eux aussi.
    // Seul le contenu de l'onglet défile, quelle que soit la longueur de la liste.
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (suspended) ...[
          _SuspendedBanner(profile: p, asking: _asking, onReactivate: _reactivate),
          const SizedBox(height: 14),
        ] else if (ch != null && !ch.canPublish) ...[
          _ReadOnlyBanner(message: ch.reasonMessage ?? l10n.servantReadOnlyDefault),
          const SizedBox(height: 14),
        ],
        Container(
          key: const ValueKey('servant-space-card'),
          padding: const EdgeInsets.all(14),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Avatar(seed: p.id, name: p.displayName, imageUrl: p.photoUrl, size: 54),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.displayName, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    ServantTypeBadge(type: p.type),
                    if (p.verified) const ServantVerifiedLabel(),
                  ]),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            // Page publique et profil : en haut, toujours à portée, quelle que soit la longueur de la liste
            Row(children: [
              Expanded(
                child: _HeaderAction(
                  key: const ValueKey('servant-view-page'),
                  icon: CupertinoIcons.eye,
                  label: l10n.servantViewPageShort,
                  onTap: () => context.push('/servants/${Uri.encodeComponent(p.slug.isEmpty ? p.id : p.slug)}'),
                ),
              ),
              if (!suspended) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _HeaderAction(
                    key: const ValueKey('servant-edit-profile'),
                    icon: CupertinoIcons.pencil,
                    label: l10n.servantEditProfileShort,
                    onTap: () => context.push('/servant-edit'),
                  ),
                ),
              ],
            ]),
          ]),
        ),
        const SizedBox(height: 10),
        _StatsRow(stats: stats),
      ]),
    );
    final top = <Widget>[
      if (canWrite) ...[
        // Publier en un geste : message seul, série ou podcast (plusieurs épisodes)
        Column(key: const ValueKey('servant-publish'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.publishSectionTitle, style: AppText.headline),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: _PublishTile(
                key: const ValueKey('publish-choose-message'),
                icon: CupertinoIcons.mic_fill,
                label: l10n.publishTileMessage,
                sub: l10n.publishTileMessageSub,
                primary: true,
                onTap: _publishMessage,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PublishTile(
                key: const ValueKey('publish-choose-series'),
                icon: CupertinoIcons.square_stack_fill,
                label: l10n.publishTileSeries,
                sub: l10n.publishTileManySub,
                onTap: () => _newSeries('SERIES'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PublishTile(
                key: const ValueKey('publish-choose-podcast'),
                icon: CupertinoIcons.dot_radiowaves_left_right,
                label: l10n.publishTilePodcast,
                sub: l10n.publishTileManySub,
                onTap: () => _newSeries('PODCAST'),
              ),
            ),
          ]),
        ]),
        // Séries en cours : épisodes restés en brouillon, à reprendre en un geste
        for (final sr in (seriesAll.value ?? const <ServantSeries>[]).where((s) => s.draftCount > 0).take(2)) ...[
          const SizedBox(height: 10),
          _ResumeCard(key: ValueKey('servant-resume-${sr.id}'), series: sr, onTap: () => _addEpisodes(sr)),
        ],
        const SizedBox(height: AppSpace.md),
      ],
    ];
    return FixedHeaderPage(
      largeTitle: l10n.servantSpaceTitle,
      header: header,
      tabs: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Segmented<String>(
          key: const ValueKey('servant-space-tabs'),
          value: _tab,
          segments: {'messages': l10n.servantTabMessages, 'series': l10n.servantTabSeries, 'podcasts': l10n.servantTabPodcasts},
          onChanged: (v) => setState(() => _tab = v),
        ),
      ),
      body: PinnedScrollBody(
        key: ValueKey('space-$_tab'),
        storageKey: 'space-$_tab',
        reselectTab: ServantSpaceScreen.tabIndex,
        onRefresh: () async {
          refreshServantSpace(ref);
          await ref.read(servantProfileProvider.notifier).reload();
        },
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: Column(key: const ValueKey('servant-space-content'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ...top,
                if (_tab == 'messages')
                  _messages(teachings, canWrite)
                else
                  _seriesList(seriesAll, _tab == 'podcasts' ? 'PODCAST' : 'SERIES', canWrite),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _messages(AsyncValue<List<ServantTeaching>> async, bool canWrite) {
    final l10n = context.l10n;
    return async.whenFade(
      loading: () => const PrayerListSkeleton(count: 2),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(servantMyTeachingsProvider)),
      data: (list) => list.isEmpty
          ? EmptyState(icon: CupertinoIcons.mic, title: l10n.servantNoMessagesTitle, message: canWrite ? l10n.servantNoMessagesBody : null)
          : InsetGroup(key: const ValueKey('servant-messages-list'), margin: EdgeInsets.zero, dividerIndent: 76, children: [
              for (final t in list) ServantTeachingRow(key: ValueKey('servant-teaching-${t.id}'), teaching: t, onTap: () => _teachingActions(t, canWrite)),
            ]),
    );
  }

  Widget _seriesList(AsyncValue<List<ServantSeries>> async, String type, bool canWrite) {
    final l10n = context.l10n;
    final podcast = type == 'PODCAST';
    return async.whenFade(
      loading: () => const PrayerListSkeleton(count: 2),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(servantMySeriesProvider)),
      data: (all) {
        final list = [for (final s in all) if (s.type == type) s];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (list.isEmpty)
            EmptyState(icon: CupertinoIcons.square_stack, title: podcast ? l10n.servantNoPodcasts : l10n.servantNoSeries, message: l10n.servantSeriesHint)
          else
            InsetGroup(key: ValueKey('servant-${podcast ? 'podcasts' : 'series'}-list'), margin: EdgeInsets.zero, dividerIndent: 68, children: [
              for (final sr in list)
                InsetRow(
                  key: ValueKey('servant-series-${sr.id}'),
                  leading: Cover(seed: sr.id, imageUrl: sr.coverUrl, size: 40, radius: 6, label: null),
                  title: sr.title,
                  subtitle: [l10n.servantEpisodeCount(sr.teachingCount), if (sr.draftCount > 0) l10n.sbatchDrafts(sr.draftCount)].join(' · '),
                  onTap: () => _openSeries(sr),
                ),
            ]),
          if (canWrite) ...[
            const SizedBox(height: 12),
            SecondaryButton(
              key: ValueKey('servant-new-${podcast ? 'podcast' : 'series'}'),
              label: podcast ? l10n.servantNewPodcast : l10n.servantNewSeries,
              icon: CupertinoIcons.add,
              onPressed: () => _newSeries(type),
            ),
          ],
        ]);
      },
    );
  }
}

/// Tuile de « Publier » : icône, libellé, précision (« Un seul fichier », « Plusieurs épisodes »).
class _PublishTile extends StatelessWidget {
  const _PublishTile({super.key, required this.icon, required this.label, required this.sub, required this.onTap, this.primary = false});
  final IconData icon;
  final String label;
  final String sub;
  final VoidCallback onTap;

  /// Le message seul, le geste le plus courant : en couleur pleine.
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = primary ? c.onAccent : c.accentText;
    return Semantics(
      button: true,
      label: '$label, $sub',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        haptic: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: 96),
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          decoration: ShapeDecoration(color: primary ? c.accent : c.accentSoft, shape: AppRadius.shape(AppRadius.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Icon(icon, size: 24, color: fg),
            const SizedBox(height: 10),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.tint(fg)),
            Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(fg.withValues(alpha: 0.8))),
          ]),
        ),
      ),
    );
  }
}

/// « « La foi » : 3 épisodes en brouillon — Reprendre ».
class _ResumeCard extends StatelessWidget {
  const _ResumeCard({super.key, required this.series, required this.onTap});
  final ServantSeries series;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.md)),
        child: Row(children: [
          Icon(series.isPodcast ? CupertinoIcons.dot_radiowaves_left_right : CupertinoIcons.square_stack, size: 20, color: c.accentText),
          const SizedBox(width: 10),
          Expanded(child: Text(l10n.sbatchInProgress(series.draftCount, series.title), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadline)),
          const SizedBox(width: 8),
          Text(l10n.sbatchResume, style: AppText.subheadlineEmphasized.tint(c.accentText)),
        ]),
      ),
    );
  }
}

/// Petit bouton de l'en-tête (page publique, modifier le profil).
class _HeaderAction extends StatelessWidget {
  const _HeaderAction({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: ShapeDecoration(color: c.tertiaryBackground, shape: AppRadius.shape(AppRadius.sm)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: c.label),
          const SizedBox(width: 6),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.copyWith(fontWeight: FontWeight.w600, color: c.label))),
        ]),
      ),
    );
  }
}

/// Cinq chiffres de la chaîne : abonnés, écoutes, messages, séries, podcasts.
class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.stats});
  final ServantChannelStats stats;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    Widget tile(String key, int value, String label) => Expanded(
          child: Column(key: ValueKey('servant-stat-$key'), children: [
            Text(formatCount(value), style: AppText.title3.copyWith(fontWeight: FontWeight.w700).tabular),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption2.tint(c.secondaryLabel)),
          ]),
        );
    return Container(
      key: const ValueKey('servant-space-followers'),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
      child: Row(children: [
        tile('followers', stats.followers, l10n.servantStatFollowers),
        tile('listens', stats.listens, l10n.servantStatListens),
        tile('teachings', stats.teachings, l10n.servantStatMessages),
        tile('series', stats.series, l10n.servantStatSeries),
        tile('podcasts', stats.podcasts, l10n.servantStatPodcasts),
      ]),
    );
  }
}

/// Bandeau « lecture seule » : pourquoi publier est impossible (motif donné par l'API).
class _ReadOnlyBanner extends StatelessWidget {
  const _ReadOnlyBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('servant-readonly'),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.danger, width: 1))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(CupertinoIcons.lock_fill, size: 20, color: c.danger),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: AppText.subheadlineEmphasized.copyWith(height: 1.4))),
      ]),
    );
  }
}

/// Bandeau « Votre page est suspendue » : motif, explication (église) et réactivation.
class _SuspendedBanner extends ConsumerWidget {
  const _SuspendedBanner({required this.profile, required this.asking, required this.onReactivate});
  final ServantProfile profile;
  final bool asking;
  final VoidCallback onReactivate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final p = profile;
    final note = p.verificationNote;
    return Container(
      key: const ValueKey('servant-suspended'),
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.danger, width: 1))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(CupertinoIcons.pause_circle_fill, size: 22, color: c.danger),
          const SizedBox(width: 10),
          Expanded(child: Text(l10n.servantSuspendedTitle, style: AppText.headline)),
        ]),
        const SizedBox(height: 8),
        Text(l10n.servantSuspendedHidden, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45)),
        if ((note ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(l10n.servantReason(note!), key: const ValueKey('servant-suspended-note'), style: AppText.subheadlineEmphasized.copyWith(height: 1.4)),
        ],
        if (p.suspendedForChurch) ...[
          const SizedBox(height: 8),
          Text(l10n.servantSuspendedChurch, key: const ValueKey('servant-suspended-church'), style: AppText.subheadline.copyWith(height: 1.45)),
          if (p.church != null) ...[
            const SizedBox(height: 4),
            Text(p.church!.name, style: AppText.subheadlineEmphasized),
          ],
        ],
        if (p.suspendedForChurch && p.church != null) ...[
          const SizedBox(height: 12),
          SecondaryButton(key: const ValueKey('servant-open-pro'), label: l10n.servantChurchCta, onPressed: () => openProSite(ref)),
        ],
        if (p.canRequestReactivation) ...[
          const SizedBox(height: 12),
          Text(l10n.servantReactivateBody, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
          const SizedBox(height: 10),
          PrimaryButton(key: const ValueKey('servant-reactivate'), label: l10n.servantReactivate, loading: asking, onPressed: onReactivate),
        ],
      ]),
    );
  }
}
