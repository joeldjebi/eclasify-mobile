import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/catalog.dart';
import '../../core/api/impact.dart';
import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/my_needs.dart';
import '../../core/storage/playback_history.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/see_all.dart' show kShelfMax;
import '../common/teaching_tiles.dart';
import '../impact/impact_widgets.dart' show needIcon;

/// Personnalisation de l'accueil, calculée sur le téléphone à partir de ce que le fidèle a choisi
/// (besoins, abonnements) et de ce qu'il écoute (historique). Rien de tout cela n'est envoyé.

/// Besoins choisis par le fidèle, dans l'ordre du choix, parmi ceux que l'API propose (un besoin
/// retiré par le Super Admin ou sans message disparaît).
final myNeedListProvider = Provider<List<Need>>((ref) {
  final chosen = ref.watch(myNeedsProvider).slugs;
  if (chosen.isEmpty) return const [];
  final all = ref.watch(needsProvider).value ?? const <Need>[];
  final bySlug = {for (final n in all) n.slug: n};
  return [for (final s in chosen) ?bySlug[s]];
});

/// Les besoins de l'API, ceux du fidèle en premier (dans l'ordre de son choix), puis les autres.
List<Need> myNeedsFirst(List<Need> needs, List<String> chosen) {
  if (chosen.isEmpty) return needs;
  final rank = {for (final (i, s) in chosen.indexed) s: i};
  final mine = needs.where((n) => rank.containsKey(n.slug)).toList()..sort((a, b) => rank[a.slug]!.compareTo(rank[b.slug]!));
  return [...mine, ...needs.where((n) => !rank.containsKey(n.slug))];
}

/// Thèmes (puces du haut de l'accueil) : ceux des besoins du fidèle d'abord.
List<ThemeInfo> myThemesFirst(List<ThemeInfo> themes, List<Need> mine) {
  if (mine.isEmpty) return themes;
  final rank = <String, int>{};
  for (final (i, n) in mine.indexed) {
    rank.putIfAbsent(n.themeSlug, () => i);
  }
  final first = themes.where((t) => rank.containsKey(t.slug)).toList()..sort((a, b) => rank[a.slug]!.compareTo(rank[b.slug]!));
  return [...first, ...themes.where((t) => !rank.containsKey(t.slug))];
}

/// Messages déjà écoutés jusqu'au bout placés après les autres (ordre gardé sinon).
/// Résumé des messages écoutés jusqu'au bout (identifiants triés) : change seulement quand un
/// message est terminé ou effacé, pas à chaque sauvegarde de la position de lecture.
String completedSignature(List<HistoryEntry> history) =>
    ([for (final e in history) if (e.completed) e.id]..sort()).join(',');

List<Teaching> listenedLast(List<Teaching> list, List<HistoryEntry> history) {
  final done = {for (final e in history) if (e.completed) e.id};
  if (done.isEmpty) return list;
  return [...list.where((t) => !done.contains(t.id)), ...list.where((t) => done.contains(t.id))];
}

/// Nouveautés des abonnements : un message de chaque église ou serviteur suivi avant d'en montrer
/// un deuxième de qui que ce soit. L'ordre des abonnements est tiré au hasard avec [seed] (stable
/// pendant la visite) ; ceux qui ont publié depuis 30 jours passent d'abord. Dans un abonnement, du
/// plus récent au plus ancien. Les messages écoutés jusqu'au bout passent après tous les autres.
List<Teaching> followedShelf(List<Teaching> feed, {required String seed, required DateTime now, List<HistoryEntry> history = const []}) {
  final done = {for (final e in history) if (e.completed) e.id};
  DateTime at(Teaching t) => t.publishedAt ?? DateTime(0);
  final seen = <String>{};
  final groups = <String, List<Teaching>>{};
  final heard = <Teaching>[];
  for (final t in feed) {
    if (!seen.add(t.id)) continue; // même message reçu par l'église et par le serviteur
    if (done.contains(t.id)) {
      heard.add(t);
    } else {
      groups.putIfAbsent(t.servant != null ? 's:${t.servant!.id}' : 'o:${t.org.id}', () => []).add(t);
    }
  }
  for (final g in groups.values) {
    g.sort((a, b) => at(b).compareTo(at(a)));
  }
  final recentSince = now.subtract(const Duration(days: 30));
  bool recent(String k) => at(groups[k]!.first).isAfter(recentSince);
  final keys = shuffleBySeed(groups.keys.toList(), seed, (k) => k);
  final order = [...keys.where(recent), ...keys.where((k) => !recent(k))];
  final out = <Teaching>[];
  for (var round = 0; out.length < groups.values.fold<int>(0, (n, g) => n + g.length); round++) {
    for (final k in order) {
      final g = groups[k]!;
      if (round < g.length) out.add(g[round]);
    }
  }
  heard.sort((a, b) => at(b).compareTo(at(a)));
  return [...out, ...heard];
}

/// Un message proposé et sa raison.
typedef ForYouItem = ({Teaching teaching, String reason});

/// Messages des thèmes des besoins choisis (3 besoins au plus, 8 messages chacun), avec le besoin.
final myNeedsTeachingsProvider = FutureProvider<List<({Teaching teaching, Need need})>>((ref) async {
  ref.watch(appLanguageProvider);
  final mine = ref.watch(myNeedListProvider).take(3).toList();
  if (mine.isEmpty) return const [];
  final seed = ref.watch(catalogSeedProvider);
  final lists = await Future.wait([
    for (final n in mine)
      ref
          .read(catalogProvider)
          .teachings(theme: n.themeSlug, limit: 8, seed: subSeed(seed, 'pour-vous-${n.slug}'))
          .timeout(const Duration(seconds: 8))
          .then((p) => [for (final t in p.items) (teaching: t, need: n)], onError: (_) => <({Teaching teaching, Need need})>[]),
  ]);
  return _interleave(lists);
});

/// « Pour vous » : messages des besoins choisis et des églises récemment écoutées, mêlés, sans ceux
/// déjà écoutés (terminés ou en cours, qui sont dans « Reprendre la lecture »). 10 au plus.
final forYouProvider = FutureProvider<List<ForYouItem>>((ref) async {
  ref.watch(appLanguageProvider);
  final l10n = AppLanguage.l10n;
  final fromNeeds = await ref.watch(myNeedsTeachingsProvider.future);
  // Églises des deux derniers messages écoutés (l'historique ne garde pas les thèmes)
  final history = ref.watch(playbackHistoryProvider);
  final orgs = <String, String>{};
  for (final e in history) {
    if (e.orgId.isEmpty || orgs.containsKey(e.orgId)) continue;
    orgs[e.orgId] = e.orgName;
    if (orgs.length == 2) break;
  }
  final seed = ref.watch(catalogSeedProvider);
  final fromHistory = await Future.wait([
    for (final MapEntry(key: id, value: name) in orgs.entries)
      ref
          .read(catalogProvider)
          .teachings(organizationId: id, limit: 8, seed: subSeed(seed, 'pour-vous-org-$id'))
          // Réseau lent : la rangée ne l'attend pas indéfiniment
          .timeout(const Duration(seconds: 8))
          .then((p) => [for (final t in p.items) (teaching: t, reason: l10n.homeForYouBecauseListened(name))],
              onError: (_) => <ForYouItem>[]),
  ]);
  final heard = {for (final e in history) e.id};
  final mixed = _interleave<ForYouItem>([
    [for (final x in fromNeeds) (teaching: x.teaching, reason: l10n.homeForYouBecauseNeed(x.need.tabLabel))],
    ...fromHistory,
  ]);
  final seen = <String>{};
  return [
    for (final x in mixed)
      if (!heard.contains(x.teaching.id) && seen.add(x.teaching.id)) x,
  ].take(kShelfMax).toList();
});

/// Un élément de chaque liste à tour de rôle : aucune source ne monopolise la rangée.
List<T> _interleave<T>(List<List<T>> lists) {
  final out = <T>[];
  for (var i = 0;; i++) {
    var any = false;
    for (final l in lists) {
      if (i < l.length) {
        out.add(l[i]);
        any = true;
      }
    }
    if (!any) return out;
  }
}

/// Une église ou un serviteur à découvrir, avec, s'il y en a une, la raison (le besoin).
typedef DiscoverItem = ({OrgSummary? org, ServantRef? servant, String? tag});

/// « Églises et serviteurs pour vous » : ceux qui publient sur les besoins du fidèle, puis la
/// sélection du jour ; jamais ceux qu'il suit déjà. 10 au plus.
final discoverForYouProvider = FutureProvider<List<DiscoverItem>>((ref) async {
  final follows = {for (final o in ref.watch(followsProvider)) o.id};
  final servants = {for (final s in ref.watch(followedServantsProvider)) s.id};
  final fromNeeds = await ref.watch(myNeedsTeachingsProvider.future);
  final daily = await ref.watch(discoverChurchesProvider.future).catchError((_) => const <OrgSummary>[]);
  final out = <DiscoverItem>[];
  final seen = <String>{};
  for (final x in fromNeeds) {
    final sv = x.teaching.servant;
    if (sv != null) {
      if (!servants.contains(sv.id) && seen.add(sv.id)) out.add((org: null, servant: sv, tag: x.need.tabLabel));
    } else {
      final o = x.teaching.org;
      if (!follows.contains(o.id) && seen.add(o.id)) out.add((org: o, servant: null, tag: x.need.tabLabel));
    }
  }
  for (final o in daily) {
    if (!follows.contains(o.id) && seen.add(o.id)) out.add((org: o, servant: null, tag: null));
  }
  return out.take(kShelfMax).toList();
});

/// Rangée « Pour vous » (rien tant qu'il n'y a rien à proposer).
class ForYouShelf extends ConsumerWidget {
  const ForYouShelf({super.key, this.filter});

  /// Filtre Audio / Vidéo de l'accueil.
  final List<Teaching> Function(List<Teaching>)? filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(forYouProvider).value ?? const <ForYouItem>[];
    final keep = filter == null ? null : {for (final t in filter!([for (final x in all) x.teaching])) t.id};
    final items = keep == null ? all : all.where((x) => keep.contains(x.teaching.id)).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    final w = shelfCardWidth(false);
    return Padding(
      key: const ValueKey('home-for-you'),
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SectionTitle(context.l10n.homeForYou, compact: true, subtitle: context.l10n.homeForYouSubtitle),
        ),
        Shelf(children: [for (final x in items) TeachingCard(teaching: x.teaching, width: w, reason: x.reason)]),
      ]),
    );
  }
}

/// Rangée « Églises et serviteurs pour vous ».
class DiscoverForYouShelf extends ConsumerWidget {
  const DiscoverForYouShelf({super.key, this.onSeeAll});
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(discoverForYouProvider).value ?? const <DiscoverItem>[];
    if (items.isEmpty) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SectionTitle(l10n.homeDiscoverForYou, compact: true, onAction: onSeeAll, subtitle: l10n.homeDiscoverForYouSubtitle),
        ),
        Shelf(
          key: const ValueKey('home-discover-for-you'),
          spacing: 8,
          children: [
            for (final d in items)
              if (d.servant != null) ServantCircle(servant: d.servant!, tag: d.tag ?? l10n.homeDiscoverServant) else OrgCircle(org: d.org!),
          ],
        ),
      ]),
    );
  }
}

/// Serviteur en cercle (comme les églises), vers sa page.
class ServantCircle extends StatelessWidget {
  const ServantCircle({super.key, required this.servant, this.tag, this.size = 88});
  final ServantRef servant;
  final String? tag;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: '${servant.displayName}, ${servant.typeName ?? context.l10n.homeDiscoverServant}',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => context.push('/servants/${servant.pageKey}'),
        child: SizedBox(
          width: size + 20,
          child: Column(children: [
            Avatar(seed: servant.id, name: servant.displayName, imageUrl: servant.photoUrl, size: size),
            const SizedBox(height: 8),
            Text(servant.displayName, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: AppText.footnoteEmphasized.copyWith(height: 1.25)),
            if (tag != null)
              Text(tag!, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppText.caption1.copyWith(fontWeight: FontWeight.w600, color: c.accentText)),
          ]),
        ),
      ),
    );
  }
}

/// Carte fermable de l'accueil (rattrapage, question des 30 jours).
class _HomeCard extends StatelessWidget {
  const _HomeCard({super.key, required this.child, required this.onClose, this.tinted = false});
  final Widget child;
  final VoidCallback onClose;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: ShapeDecoration(
        color: tinted ? c.accentSoft : c.secondaryBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(tinted ? 24 : 20)),
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Padding(padding: const EdgeInsets.only(right: 28), child: child),
        Positioned(
          right: -12,
          top: -12,
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: onClose,
            child: Semantics(label: context.l10n.homeCardClose, child: Icon(CupertinoIcons.xmark, size: 16, color: c.secondaryLabel)),
          ),
        ),
      ]),
    );
  }
}

/// « Suivez vos églises et serviteurs » : pour le fidèle qui ne suit personne (jusqu'à ce qu'il la ferme).
class FollowCatchUpCard extends ConsumerWidget {
  const FollowCatchUpCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: _HomeCard(
        key: const ValueKey('home-follow-card'),
        tinted: true,
        onClose: () => ref.read(dismissedHomeCardsProvider.notifier).dismiss(DismissedHomeCardsNotifier.follow),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.homeFollowCardTitle, style: AppText.title3.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(l10n.homeFollowCardMessage, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
          const SizedBox(height: 14),
          CupertinoButton(
            key: const ValueKey('home-follow-card-action'),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            minimumSize: const Size(0, 44),
            color: c.accent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            onPressed: () => context.push('/welcome'),
            child: Text(l10n.homeFollowCardAction, style: AppText.subheadlineEmphasized.tint(c.onAccent)),
          ),
        ]),
      ),
    );
  }
}

/// « Que vivez-vous en ce moment ? » : un toucher sur un besoin l'ajoute (pas de page à ouvrir).
class NeedsPromptCard extends ConsumerWidget {
  const NeedsPromptCard({super.key, required this.needs});
  final List<Need> needs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _HomeCard(
        key: const ValueKey('home-needs-card'),
        onClose: () => ref.read(dismissedHomeCardsProvider.notifier).dismiss(DismissedHomeCardsNotifier.needs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.homeNeedsCardTitle, style: AppText.headline.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(l10n.homeNeedsCardMessage, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in needs.take(4))
              _SmallPill(
                key: ValueKey('home-needs-card-${n.slug}'),
                label: n.tabLabel,
                icon: needIcon(n.icon),
                onTap: () {
                  Haptics.selection();
                  ref.read(myNeedsProvider.notifier).add(n.slug);
                },
              ),
            _SmallPill(label: l10n.homeNeedsCardAll, link: true, onTap: () => context.push('/welcome?step=needs')),
          ]),
        ]),
      ),
    );
  }
}

/// « Vivez-vous toujours ceci ? » : 30 jours après le choix.
class NeedsReviewCard extends ConsumerWidget {
  const NeedsReviewCard({super.key, required this.mine});
  final List<Need> mine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final names = mine.map((n) => n.tabLabel).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _HomeCard(
        key: const ValueKey('home-needs-review'),
        onClose: () => ref.read(myNeedsProvider.notifier).dismissReview(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.homeNeedsReviewTitle, style: AppText.headline.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(names, style: AppText.subheadline.tint(c.secondaryLabel)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _SmallPill(
              key: const ValueKey('home-needs-review-keep'),
              label: l10n.homeNeedsReviewKeep,
              onTap: () => ref.read(myNeedsProvider.notifier).confirm(),
            ),
            _SmallPill(
              key: const ValueKey('home-needs-review-change'),
              label: l10n.homeNeedsReviewChange,
              link: true,
              onTap: () {
                ref.read(myNeedsProvider.notifier).dismissReview();
                context.push('/welcome?step=needs');
              },
            ),
          ]),
        ]),
      ),
    );
  }
}

class _SmallPill extends StatelessWidget {
  const _SmallPill({super.key, required this.label, required this.onTap, this.icon, this.link = false});
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool link;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: link
              ? null
              : ShapeDecoration(color: c.background, shape: StadiumBorder(side: BorderSide(color: c.separator, width: 0.5))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 16, color: c.accentText), const SizedBox(width: 6)],
            Flexible(
              child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.tint(link ? c.accentText : c.label)),
            ),
          ]),
        ),
      ),
    );
  }
}
