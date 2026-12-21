import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/friendly_errors.dart';
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_channel_models.dart';
import '../../core/servants/servant_media_picker.dart';
import '../../core/servants/servant_repository.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/prayer_widgets.dart' show PrayerListSkeleton;
import 'servant_teaching_tools.dart';
import 'servant_widgets.dart';

/// Page d'une de mes séries ou d'un de mes podcasts (depuis Mon espace) : sa carte, ses épisodes avec
/// leurs états et leurs actions (modifier, publier, retirer, supprimer), ajouter des épisodes,
/// publier les brouillons d'un coup, changer l'ordre, modifier ou supprimer la série.
class ServantShelfScreen extends ConsumerStatefulWidget {
  const ServantShelfScreen({super.key, required this.seriesId});
  final String seriesId;

  @override
  ConsumerState<ServantShelfScreen> createState() => _ServantShelfScreenState();
}

class _ServantShelfScreenState extends ConsumerState<ServantShelfScreen> {
  /// Ordre en cours de modification (null : lecture).
  List<ServantTeaching>? _ordering;
  bool _busy = false;
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  /// Tant qu'un épisode est en conversion, la liste se recharge de temps en temps.
  void _syncPolling(bool processing) {
    if (processing && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 8), (_) {
        if (mounted) ref.invalidate(servantSeriesEpisodesProvider(widget.seriesId));
      });
    } else if (!processing && _poll != null) {
      _poll!.cancel();
      _poll = null;
    }
  }

  Future<void> _refresh() async {
    refreshServantSpace(ref);
    await ref.read(servantSeriesEpisodesProvider(widget.seriesId).future).catchError((_) => const <ServantTeaching>[]);
  }

  Future<void> _addEpisodes() async {
    await context.push('/servant-series?series=${widget.seriesId}');
    if (mounted) refreshServantSpace(ref);
  }

  Future<void> _edit() async {
    await context.push('/servant-shelf/${widget.seriesId}/edit');
    if (mounted) refreshServantSpace(ref);
  }

  Future<void> _publishDrafts(int count) async {
    final l10n = context.l10n;
    setState(() => _busy = true);
    final repo = ref.read(servantRepositoryProvider);
    var n = 0;
    await servantRun(context, ref, () async => n = await repo.publishSeries(widget.seriesId));
    if (!mounted) return;
    setState(() => _busy = false);
    if (n > 0) showBanner(context, l10n.sbatchPublished(n), kind: BannerKind.success);
  }

  Future<void> _delete(ServantSeries sr) async {
    final l10n = context.l10n;
    final router = GoRouter.of(context);
    final ok = await servantConfirm(context, l10n.servantDeleteSeriesTitle, l10n.servantDeleteSeriesBody(sr.title), l10n.servantActionDelete);
    if (!ok || !mounted) return;
    final done = await servantRun(context, ref, () => ref.read(servantRepositoryProvider).deleteSeries(sr.id), done: l10n.servantSeriesDeleted);
    if (done && mounted) router.pop();
  }

  Future<void> _saveOrder() async {
    final list = _ordering;
    if (list == null) return;
    final l10n = context.l10n;
    setState(() => _busy = true);
    final ok = await servantRun(context, ref, () => ref.read(servantRepositoryProvider).reorderEpisodes(widget.seriesId, [for (final t in list) t.id]), done: l10n.shelfOrderSaved);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _ordering = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final seriesAsync = ref.watch(servantMySeriesProvider);
    final episodesAsync = ref.watch(servantSeriesEpisodesProvider(widget.seriesId));
    final canWrite = ref.watch(servantChannelProvider).value?.canPublish ?? false;
    final sr = seriesAsync.value?.where((s) => s.id == widget.seriesId).firstOrNull;
    final episodes = episodesAsync.value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncPolling(episodes?.any((t) => t.visibility == ServantVisibility.processing) ?? false);
    });

    Widget body;
    if (sr == null) {
      body = PinnedScrollBody(storageKey: 'shelf-wait', slivers: [
        SliverToBoxAdapter(
          child: seriesAsync.hasError
              ? ErrorView(error: seriesAsync.error!, onRetry: () => ref.invalidate(servantMySeriesProvider))
              : seriesAsync.isLoading
                  ? const Padding(padding: EdgeInsets.all(40), child: Center(child: CupertinoActivityIndicator()))
                  : EmptyState(icon: CupertinoIcons.square_stack, title: l10n.shelfNotFound),
        ),
      ]);
    } else if (_ordering != null) {
      body = _orderingBody();
    } else {
      body = PinnedScrollBody(storageKey: 'shelf-${widget.seriesId}', onRefresh: _refresh, slivers: [
        SliverToBoxAdapter(child: _content(sr, episodesAsync, canWrite)),
      ]);
    }
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Semantics(
          header: true,
          child: Text(sr?.title ?? '', key: const ValueKey('shelf-title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
        ),
      ),
      body: body,
    );
  }

  Widget _content(ServantSeries sr, AsyncValue<List<ServantTeaching>> episodesAsync, bool canWrite) {
    final c = context.colors;
    final l10n = context.l10n;
    final list = episodesAsync.value;
    final online = list?.where((t) => t.isPublished).length ?? sr.publishedCount;
    final drafts = list?.where((t) => t.isDraft).length ?? sr.draftCount;
    final total = list?.length ?? sr.teachingCount;
    final counts = [l10n.shelfEpisodes(total), if (online > 0) l10n.shelfOnline(online), if (drafts > 0) l10n.sbatchDrafts(drafts)].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          key: const ValueKey('shelf-card'),
          padding: const EdgeInsets.all(14),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Cover(seed: sr.id, imageUrl: sr.coverUrl, size: 76, radius: 10, label: null),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(sr.isPodcast ? CupertinoIcons.dot_radiowaves_left_right : CupertinoIcons.square_stack, size: 14, color: c.accentText),
                    const SizedBox(width: 5),
                    Text(sr.isPodcast ? l10n.servantNewKindPodcast : l10n.servantNewKindSeries, style: AppText.footnoteEmphasized.tint(c.accentText)),
                  ]),
                  const SizedBox(height: 4),
                  Text(counts, key: const ValueKey('shelf-counts'), style: AppText.subheadline.tint(c.secondaryLabel)),
                ]),
              ),
            ]),
            if (sr.description.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(sr.description.trim(), key: const ValueKey('shelf-description'), maxLines: 5, overflow: TextOverflow.ellipsis, style: AppText.subheadline.copyWith(height: 1.4)),
            ],
            if (canWrite) ...[
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: _Chip(key: const ValueKey('shelf-edit'), icon: CupertinoIcons.pencil, label: l10n.shelfEdit, onTap: _edit)),
                if (total > 1) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Chip(
                      key: const ValueKey('shelf-reorder'),
                      icon: CupertinoIcons.arrow_up_arrow_down,
                      label: l10n.shelfReorder,
                      onTap: list == null ? null : () => setState(() => _ordering = [...list]),
                    ),
                  ),
                ],
                if (total == 0) ...[
                  const SizedBox(width: 8),
                  Expanded(child: _Chip(key: const ValueKey('shelf-delete'), icon: CupertinoIcons.trash, label: l10n.shelfDelete, danger: true, onTap: () => _delete(sr))),
                ],
              ]),
            ],
          ]),
        ),
        if (canWrite) ...[
          const SizedBox(height: 12),
          PrimaryButton(key: const ValueKey('shelf-add'), label: l10n.sbatchAddTitle, icon: CupertinoIcons.add_circled_solid, onPressed: _addEpisodes),
        ],
        if (canWrite && drafts > 0) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('shelf-drafts'),
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.md)),
            child: Row(children: [
              Expanded(child: Text(l10n.shelfDraftsBanner(drafts), style: AppText.subheadline)),
              _busy
                  ? const Padding(padding: EdgeInsets.all(12), child: CupertinoActivityIndicator())
                  : CupertinoButton(
                      key: const ValueKey('shelf-publish-drafts'),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(44, 44),
                      onPressed: () => _publishDrafts(drafts),
                      child: Text(l10n.shelfPublishDrafts(drafts), style: AppText.subheadlineEmphasized.tint(c.accentText)),
                    ),
            ]),
          ),
        ],
        ServantFieldLabel(l10n.shelfEpisodesTitle),
        episodesAsync.when(
          loading: () => const PrayerListSkeleton(count: 2),
          error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(servantSeriesEpisodesProvider(widget.seriesId))),
          data: (list) => list.isEmpty
              ? EmptyState(icon: CupertinoIcons.music_note_list, title: l10n.shelfEmptyTitle, message: canWrite ? l10n.shelfEmptyBody : null)
              : InsetGroup(key: const ValueKey('shelf-episodes'), margin: EdgeInsets.zero, dividerIndent: 76, children: [
                  for (final t in list)
                    ServantTeachingRow(key: ValueKey('shelf-episode-${t.id}'), teaching: t, inSeries: true, onTap: () => showServantTeachingActions(context, ref, t, canWrite: canWrite)),
                ]),
        ),
        if (canWrite && total > 0) ...[
          const SizedBox(height: 12),
          Text(l10n.shelfNotEmptyNote, style: AppText.footnote.tint(c.tertiaryLabel)),
        ],
      ]),
    );
  }

  /// Mode « Ordre » : glisser les épisodes, puis enregistrer (ou annuler).
  Widget _orderingBody() {
    final c = context.colors;
    final l10n = context.l10n;
    final list = _ordering!;
    return Column(children: [
      Expanded(
        child: PinnedScrollBody(storageKey: 'shelf-order', slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Text(l10n.shelfReorderHint, style: AppText.subheadline.tint(c.secondaryLabel)),
            ),
          ),
          SliverReorderableList(
            itemCount: list.length,
            onReorder: (from, to) => setState(() {
              if (to > from) to--;
              list.insert(to, list.removeAt(from));
            }),
            proxyDecorator: (child, _, _) => DecoratedBox(
              decoration: BoxDecoration(boxShadow: [BoxShadow(color: c.label.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6))]),
              child: child,
            ),
            itemBuilder: (_, i) {
              final t = list[i];
              return Padding(
                key: ValueKey('order-${t.id}'),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                  decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
                  child: Row(children: [
                    SizedBox(width: 28, child: Text('${i + 1}', style: AppText.subheadlineEmphasized.tint(c.secondaryLabel).tabular)),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t.title, key: ValueKey('order-title-$i'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                        Text(servantVisibilityLabel(l10n, t), style: AppText.caption1.tint(c.tertiaryLabel)),
                      ]),
                    ),
                    ReorderableDragStartListener(
                      index: i,
                      child: SizedBox(width: 48, height: 44, child: Icon(CupertinoIcons.line_horizontal_3, key: ValueKey('order-handle-$i'), size: 22, color: c.secondaryLabel)),
                    ),
                  ]),
                ),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ]),
      ),
      DecoratedBox(
        decoration: BoxDecoration(color: c.background, border: Border(top: BorderSide(color: c.separator, width: 0.5))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
              Expanded(flex: 2, child: SecondaryButton(key: const ValueKey('order-cancel'), height: 54, label: l10n.commonCancel, onPressed: _busy ? null : () => setState(() => _ordering = null))),
              const SizedBox(width: 10),
              Expanded(flex: 3, child: PrimaryButton(key: const ValueKey('order-save'), label: l10n.shelfSaveOrder, loading: _busy, onPressed: _saveOrder)),
            ]),
          ),
        ),
      ),
    ]);
  }
}

/// Petit bouton de la carte de la série.
class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.icon, required this.label, required this.onTap, this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = danger ? c.danger : c.label;
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: ShapeDecoration(color: c.tertiaryBackground, shape: AppRadius.shape(AppRadius.sm)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.copyWith(fontWeight: FontWeight.w600, color: color))),
        ]),
      ),
    );
  }
}

/// Modifier une série ou un podcast : nom, description, pochette, langue.
class ServantSeriesEditScreen extends ConsumerStatefulWidget {
  const ServantSeriesEditScreen({super.key, required this.seriesId});
  final String seriesId;

  @override
  ConsumerState<ServantSeriesEditScreen> createState() => _ServantSeriesEditScreenState();
}

class _ServantSeriesEditScreenState extends ConsumerState<ServantSeriesEditScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  String _language = 'fr';
  ServantSeries? _series;
  PickedMedia? _cover;
  ServantMedia? _coverMedia;
  bool _coverUploading = false;
  String? _coverError;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _init(ServantSeries s) {
    _series = s;
    _title.text = s.title;
    _description.text = s.description;
    _language = s.language == 'en' ? 'en' : 'fr';
  }

  Future<void> _pickCover() async {
    final l10n = context.l10n;
    final limits = ref.read(servantChannelProvider).value?.limits ?? const ServantLimits();
    final m = await ref.read(servantMediaPickerProvider).pick(ServantMediaKind.image);
    if (m == null || !mounted) return;
    if (m.sizeBytes > limits.imageMaxBytes) {
      setState(() => _coverError = l10n.servantErrTooHeavy(formatBytes(limits.imageMaxBytes)));
      return;
    }
    setState(() {
      _cover = m;
      _coverMedia = null;
      _coverError = null;
      _coverUploading = true;
    });
    try {
      final media = await ref.read(servantRepositoryProvider).uploadMedia(ServantMediaKind.image, m.path, contentType: m.contentType);
      if (mounted && _cover == m) setState(() => _coverMedia = media);
    } catch (e) {
      if (mounted) {
        setState(() {
          _cover = null;
          _coverError = friendlyMessage(e);
        });
      }
    } finally {
      if (mounted) setState(() => _coverUploading = false);
    }
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (_title.text.trim().length < servantTitleMin) {
      setState(() => _error = l10n.servantErrSeriesTitle);
      return;
    }
    if (_coverUploading) {
      setState(() => _error = l10n.servantErrCoverBusy);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final router = GoRouter.of(context);
    try {
      await ref.read(servantRepositoryProvider).updateSeries(widget.seriesId, title: _title.text, description: _description.text, language: _language, coverId: _coverMedia?.id);
      if (!mounted) return;
      refreshServantSpace(ref);
      showBanner(context, l10n.shelfSaved, kind: BannerKind.success);
      router.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final all = ref.watch(servantMySeriesProvider);
    final found = all.value?.where((s) => s.id == widget.seriesId).firstOrNull;
    if (_series == null && found != null) _init(found);
    final s = _series;
    final podcast = s?.isPodcast ?? false;
    Widget body;
    if (s == null) {
      body = PinnedScrollBody(storageKey: 'series-edit-wait', slivers: [
        SliverToBoxAdapter(
          child: all.hasError
              ? ErrorView(error: all.error!, onRetry: () => ref.invalidate(servantMySeriesProvider))
              : all.isLoading
                  ? const Padding(padding: EdgeInsets.all(40), child: Center(child: CupertinoActivityIndicator()))
                  : EmptyState(icon: CupertinoIcons.square_stack, title: l10n.shelfNotFound),
        ),
      ]);
    } else {
      final hasCover = _cover != null || s.coverUrl != null;
      body = Column(children: [
        Expanded(
          child: PinnedScrollBody(storageKey: 'series-edit', slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ServantFieldLabel(l10n.sbatchFieldTitle),
                  servantField(context, _title, podcast ? l10n.sbatchTitleHintPodcast : l10n.sbatchTitleHintSeries, key: const ValueKey('series-edit-title'), maxLength: 150),
                  ServantFieldLabel(l10n.sbatchFieldDescription),
                  servantField(context, _description, l10n.sbatchDescriptionHint, key: const ValueKey('series-edit-description'), minLines: 3, maxLength: 2000),
                  ServantFieldLabel(l10n.servantFieldCover),
                  Row(children: [
                    Cover(seed: s.id, imageUrl: s.coverUrl, size: 48, radius: 8, label: null),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(_cover?.name ?? (hasCover ? l10n.servantCoverKept : l10n.sbatchCoverNone),
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadline.tint(_cover != null ? c.label : c.secondaryLabel)),
                    ),
                    if (_coverUploading) const CupertinoActivityIndicator(),
                    CupertinoButton(
                      key: const ValueKey('series-edit-cover'),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(44, 44),
                      onPressed: _coverUploading ? null : _pickCover,
                      child: Text(hasCover ? l10n.servantChangeFile : l10n.servantAddCover, style: AppText.subheadline.tint(c.accentText)),
                    ),
                  ]),
                  if (_coverError != null) Text(_coverError!, style: AppText.footnote.tint(c.danger)),
                  ServantFieldLabel(l10n.servantFieldLanguage),
                  Segmented<String>(key: const ValueKey('series-edit-language'), value: _language, segments: {'fr': l10n.servantLangFr, 'en': l10n.servantLangEn}, onChanged: (v) => setState(() => _language = v)),
                ]),
              ),
            ),
          ]),
        ),
        DecoratedBox(
          decoration: BoxDecoration(color: c.background, border: Border(top: BorderSide(color: c.separator, width: 0.5))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_error!, key: const ValueKey('series-edit-error'), style: AppText.footnote.tint(c.danger).copyWith(height: 1.35)),
                  ),
                PrimaryButton(key: const ValueKey('series-edit-save'), label: l10n.commonSave, loading: _saving, onPressed: _save),
              ]),
            ),
          ),
        ),
      ]);
    }
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Semantics(header: true, child: Text(podcast ? l10n.shelfEditPodcastTitle : l10n.shelfEditSeriesTitle, style: AppText.largeTitle)),
      ),
      body: body,
    );
  }
}
