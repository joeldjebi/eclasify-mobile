import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/friendly_errors.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_channel_models.dart';
import '../../core/servants/servant_models.dart';
import '../../core/servants/servant_repository.dart';
import '../../core/servants/servant_state.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../common/teaching_tiles.dart' show TeachingRow;
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../../ui/async_fade.dart';
import '../common/sheets.dart';
import '../prayer/intercession_widgets.dart' show showReportSheet;
import '../prayer/prayer_widgets.dart' show PrayerListSkeleton;
import 'servant_widgets.dart';

/// Page publique d'un serviteur (par adresse ou identifiant) : photo, nom, type, « Vérifié », lieu,
/// présentation, réseaux, abonnés, « Suivre » / « Abonné » et « Signaler ». C'est ma page
/// (`isMine`) : « C'est votre page », sans suivre ni signaler.
class ServantPageScreen extends ConsumerStatefulWidget {
  const ServantPageScreen({super.key, required this.slug});
  final String slug;

  @override
  ConsumerState<ServantPageScreen> createState() => _ServantPageScreenState();
}

class _ServantPageScreenState extends ConsumerState<ServantPageScreen> {
  /// Abonnement modifié ici (prime sur la réponse de la page tant qu'elle n'est pas rechargée).
  ({bool following, int followers})? _follow;
  bool _busy = false;

  Future<void> _toggle(PublicServant s) async {
    final following = _follow?.following ?? s.following;
    if (_busy) return;
    if (!following && !await requireLogin(context, ref, reason: context.l10n.servantFollowReason(s.displayName))) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(servantRepositoryProvider);
      final r = following ? await repo.unfollow(s.id) : await repo.follow(s.id);
      ref.read(followedServantsProvider.notifier).set(s.toRef(), r.following);
      if (mounted) setState(() => _follow = (following: r.following, followers: r.followers));
    } catch (e) {
      if (mounted) showBanner(context, friendlyMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final async = ref.watch(servantPageProvider(widget.slug));
    final s = async.value;
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Semantics(header: true, child: Text(s?.displayName ?? l10n.servantSectionTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
      ),
      body: PinnedScrollBody(
        storageKey: 'servant-page-${widget.slug}',
        onRefresh: () async {
          setState(() => _follow = null);
          ref.invalidate(servantPageProvider(widget.slug));
          ref.invalidate(servantPublicTeachingsProvider);
        },
        slivers: [
          SliverToBoxAdapter(
            child: s == null
                ? (async.hasError
                    ? ErrorView(error: async.error!, onRetry: () => ref.invalidate(servantPageProvider(widget.slug)))
                    : const PrayerListSkeleton(count: 2))
                : _content(context, s),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, PublicServant s) {
    final c = context.colors;
    final l10n = context.l10n;
    final signedIn = ref.watch(meProvider) != null;
    final following = _follow?.following ?? s.following;
    final followers = _follow?.followers ?? s.followers;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Avatar(seed: s.id, name: s.displayName, imageUrl: s.photoUrl, size: 84),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Align(alignment: AlignmentDirectional.centerStart, child: ServantTypeBadge(type: s.type)),
              const SizedBox(height: 6),
              if (s.verified) const ServantVerifiedLabel(),
              if (s.place.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(s.place, key: const ValueKey('servant-place'), style: AppText.footnote.tint(c.secondaryLabel)),
              ],
              const SizedBox(height: 4),
              Text(l10n.servantFollowers(followers), key: const ValueKey('servant-followers'), style: AppText.footnote.tint(c.secondaryLabel).tabular),
            ]),
          ),
        ]),
        if (s.bio.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(s.bio, key: const ValueKey('servant-bio-text'), style: AppText.body.copyWith(height: 1.45)),
        ],
        const SizedBox(height: 16),
        if (s.isMine)
          Container(
            key: const ValueKey('servant-is-mine'),
            padding: const EdgeInsets.all(14),
            decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.lg)),
            child: Row(children: [
              Icon(CupertinoIcons.person_crop_circle_fill, size: 22, color: c.accentText),
              const SizedBox(width: 10),
              Expanded(child: Text(l10n.servantMine, style: AppText.subheadlineEmphasized)),
            ]),
          )
        else
          Center(
            child: FollowButton(
              key: const ValueKey('servant-follow'),
              following: following,
              onPressed: () => _toggle(s),
            ),
          ),
        if (s.series.isNotEmpty) ...[
          const SizedBox(height: 20),
          _ShelfGroup(key: const ValueKey('servant-series'), header: l10n.servantSeriesHeader, shelves: s.series),
        ],
        if (s.podcasts.isNotEmpty) ...[
          const SizedBox(height: 20),
          _ShelfGroup(key: const ValueKey('servant-podcasts'), header: l10n.servantPodcastsHeader, shelves: s.podcasts),
        ],
        const SizedBox(height: 20),
        _MessagesList(servantId: s.id),
        if (s.links.isNotEmpty) ...[
          const SizedBox(height: 20),
          InsetGroup(margin: EdgeInsets.zero, header: l10n.servantNetworks, children: [
            for (final e in s.links.entries)
              InsetRow(
                key: ValueKey('servant-link-${e.key}'),
                icon: servantLinkIcon(e.key),
                title: servantLinkLabel(context, e.key),
                subtitle: e.value.replaceFirst(RegExp(r'^https://(www\.)?'), ''),
                onTap: () => _open(e.value),
              ),
          ]),
        ],
        if (signedIn && !s.isMine)
          Center(
            child: CupertinoButton(
              key: const ValueKey('servant-report'),
              minimumSize: const Size(44, 44),
              onPressed: () => showReportSheet(
                context,
                id: s.id,
                name: s.displayName,
                send: (ref, id, reason) => ref.read(servantRepositoryProvider).report(id, reason),
                alreadyText: l10n.servantReportedAlready,
              ),
              child: Text(l10n.servantReport, style: AppText.subheadline.tint(c.secondaryLabel)),
            ),
          ),
      ]),
    );
  }

  void _open(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return;
    ref.read(servantLinkOpenerProvider)(uri);
  }
}

/// Séries ou podcasts d'un serviteur : un tap ouvre la série.
class _ShelfGroup extends StatelessWidget {
  const _ShelfGroup({super.key, required this.header, required this.shelves});
  final String header;
  final List<ServantShelf> shelves;

  @override
  Widget build(BuildContext context) => InsetGroup(margin: EdgeInsets.zero, header: header, dividerIndent: 68, children: [
        for (final sh in shelves)
          InsetRow(
            key: ValueKey('servant-shelf-${sh.id}'),
            leading: Cover(seed: sh.id, imageUrl: sh.coverUrl, size: 40, radius: 6, label: null),
            title: sh.title,
            subtitle: context.l10n.servantEpisodeCount(sh.episodeCount),
            onTap: () => context.openSeries(sh.id),
          ),
      ]);
}

/// Messages en ligne du serviteur (`GET /catalog/teachings?servantId=`), les plus récents d'abord.
class _MessagesList extends ConsumerWidget {
  const _MessagesList({required this.servantId});
  final String servantId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final async = ref.watch(servantPublicTeachingsProvider(servantId));
    return Column(key: const ValueKey('servant-messages'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l10n.servantMessagesHeader, style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      async.whenFade(
        data: (items) => items.isEmpty
            ? Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(l10n.servantNoMessages, style: AppText.subheadline.tint(c.secondaryLabel)))
            : Column(children: [for (final t in items) TeachingRow(key: ValueKey('servant-message-${t.id}'), teaching: t, padding: const EdgeInsets.symmetric(vertical: 7))]),
        loading: () => const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Center(child: CupertinoActivityIndicator())),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(servantPublicTeachingsProvider(servantId))),
      ),
    ]);
  }
}
