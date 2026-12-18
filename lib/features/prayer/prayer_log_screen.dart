import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/i18n.dart';
import '../../core/prayer/intercession_models.dart';
import '../../core/prayer/prayer_repository.dart';
import '../../ui/page.dart';
import '../../ui/spinner.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'intercession_widgets.dart';
import 'prayer_widgets.dart';

/// « Historique des prières » d'une de mes demandes : engagements, prières pointées et arrêts des
/// intercesseurs, du plus récent au plus ancien ; la suite se charge en défilant (`nextBefore`).
class PrayerLogScreen extends ConsumerStatefulWidget {
  const PrayerLogScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PrayerLogScreen> createState() => _PrayerLogScreenState();
}

class _PrayerLogScreenState extends ConsumerState<PrayerLogScreen> {
  final _items = <PrayerLogEntry>[];
  String? _next;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(prayerRepositoryProvider).prayerLog(widget.id);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _next = page.nextBefore;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _more() async {
    if (_next == null || _loadingMore || _loading) return;
    setState(() => _loadingMore = true);
    try {
      final page = await ref.read(prayerRepositoryProvider).prayerLog(widget.id, before: _next);
      if (!mounted) return;
      final known = _items.map((e) => e.id).toSet();
      setState(() {
        _items.addAll(page.items.where((e) => !known.contains(e.id)));
        _next = page.nextBefore;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.colors;
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(l10n.prayerLogTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
          const SizedBox(height: 4),
          Text(l10n.prayerLogLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
        ]),
      ),
      body: PinnedScrollBody(storageKey: 'prayer-log-${widget.id}', onRefresh: _load, slivers: [
        if (_loading)
          const SliverToBoxAdapter(child: PrayerListSkeleton(count: 3))
        else if (_error != null)
          SliverToBoxAdapter(child: ErrorView(error: _error!, onRetry: _load))
        else if (_items.isEmpty)
          SliverToBoxAdapter(child: EmptyState(icon: CupertinoIcons.clock, title: l10n.prayerLogEmpty, message: l10n.prayerLogEmptyText))
        else ...[
          SliverList.builder(
            itemCount: _items.length,
            itemBuilder: (context, i) {
              if (i >= _items.length - 3) WidgetsBinding.instance.addPostFrameCallback((_) => _more());
              return Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: _LogRow(entry: _items[i]));
            },
          ),
          if (_loadingMore) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(16), child: AppSpinner())),
        ],
      ]),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry});
  final PrayerLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final e = entry;
    final at = e.at;
    final when = at == null ? '' : '${DateFormat.MMMd(context.intlLocale).format(at)} ${l10n.prayerLogAt} ${DateFormat.Hm(context.intlLocale).format(at)}';
    final name = e.intercessor.displayName;
    final (icon, text) = switch (e.type) {
      PrayerLogType.prayed => (
          CupertinoIcons.hand_raised_fill,
          e.slotTime == null ? l10n.prayerLogPrayed(name, when) : l10n.prayerLogPrayedSlot(name, when, e.slotTime!),
        ),
      PrayerLogType.committed => (CupertinoIcons.heart_fill, l10n.prayerLogCommitted(name, when)),
      PrayerLogType.ended => (CupertinoIcons.pause_circle_fill, l10n.prayerLogEnded(name, when)),
    };
    final reason = e.type == PrayerLogType.ended ? endReasonLabel(l10n, e.endReason) : null;
    return Container(
      key: ValueKey('log-${e.id}'),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Avatar(seed: e.intercessor.id, name: name, imageUrl: e.intercessor.photoUrl, size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: AppText.subheadline.copyWith(height: 1.4)),
            if (reason != null) ...[
              const SizedBox(height: 2),
              Text(l10n.prayerReason(reason), key: ValueKey('log-reason-${e.id}'), style: AppText.footnote.tint(c.secondaryLabel)),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        Icon(icon, size: 16, color: e.type == PrayerLogType.prayed ? c.accentText : c.secondaryLabel),
      ]),
    );
  }
}
