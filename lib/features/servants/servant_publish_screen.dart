import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/friendly_errors.dart';
import '../../core/api/models.dart' show ThemeInfo;
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_channel_models.dart';
import '../../core/servants/servant_media_picker.dart';
import '../../core/servants/servant_repository.dart';
import '../../core/servants/servant_state.dart';
import '../../core/testimony/recording.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../impact/testify_media_panels.dart' show recordingErrorText;
import 'servant_widgets.dart';

/// Où en est le fichier du message.
enum PublishStage { none, measuring, uploading, processing, ready, failed }

/// Publier un message (ou modifier un message existant quand [editId] est donné) : fichier audio ou
/// vidéo (choisi ou enregistré), contrôle de durée et de taille avant l'envoi, envoi avec progression,
/// suivi du traitement, puis titre, description, langue, thèmes, pochette et série ou podcast.
class ServantPublishScreen extends ConsumerStatefulWidget {
  const ServantPublishScreen({super.key, this.editId});
  final String? editId;

  @override
  ConsumerState<ServantPublishScreen> createState() => _ServantPublishScreenState();
}

class _ServantPublishScreenState extends ConsumerState<ServantPublishScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _newSeriesTitle = TextEditingController();

  // Fichier du message
  ServantMediaKind? _kind;
  PickedMedia? _file;
  PublishStage _stage = PublishStage.none;
  double _progress = 0;
  ServantMedia? _media;
  String? _fileError;
  Timer? _pollTimer;
  int _attempt = 0; // invalide un envoi abandonné quand on change de fichier

  // Champs
  late String _language;
  final Set<String> _themeIds = {};
  bool _themesTouched = false;
  bool _commentsEnabled = true;

  // Pochette
  PickedMedia? _cover;
  ServantMedia? _coverMedia;
  bool _coverUploading = false;
  bool _coverRemoved = false;
  String? _coverError;

  // Série ou podcast : none | existing | new
  String _seriesMode = 'none';
  String? _seriesId;
  String _newType = 'SERIES';

  // Modification d'un message existant
  ServantTeaching? _editing;
  bool _editInit = false;

  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.editId != null;

  @override
  void initState() {
    super.initState();
    _language = ref.read(appLanguageProvider) == 'en' ? 'en' : 'fr';
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _title.dispose();
    _description.dispose();
    _newSeriesTitle.dispose();
    super.dispose();
  }

  // ── Fichier ──

  Future<void> _choose(ServantMediaKind kind) async {
    final m = await ref.read(servantMediaPickerProvider).pick(kind);
    if (m == null || !mounted) return;
    await _accept(kind, m);
  }

  Future<void> _record() async {
    final limits = ref.read(servantChannelProvider).value?.limits ?? const ServantLimits();
    final m = await showCupertinoModalPopup<PickedMedia>(
      context: context,
      useRootNavigator: true,
      builder: (_) => ServantRecordSheet(maxSec: limits.audioMaxSec),
    );
    if (m == null || !mounted) return;
    await _accept(ServantMediaKind.audio, m);
  }

  String _problemText(ServantFileProblem p, ServantMediaKind kind, ServantLimits limits) {
    final l10n = context.l10n;
    return switch (p) {
      ServantFileProblem.tooHeavy => l10n.servantErrTooHeavy(formatBytes(limits.maxBytes(kind))),
      ServantFileProblem.unreadable => l10n.servantErrUnreadable,
      ServantFileProblem.tooLong => kind == ServantMediaKind.video ? l10n.servantErrVideoTooLong(limits.videoMaxMinutes) : l10n.servantErrAudioTooLong(limits.audioMaxMinutes),
    };
  }

  /// Contrôle local (taille, durée) puis envoi : rien ne part si le fichier dépasse les limites.
  Future<void> _accept(ServantMediaKind kind, PickedMedia m) async {
    final attempt = ++_attempt;
    _pollTimer?.cancel();
    final limits = ref.read(servantChannelProvider).value?.limits ?? const ServantLimits();
    setState(() {
      _kind = kind;
      _file = m;
      _media = null;
      _fileError = null;
      _stage = PublishStage.measuring;
      _progress = 0;
    });
    final picker = ref.read(servantMediaPickerProvider);
    final duration = m.durationSec ?? await picker.durationSec(m.path);
    if (!mounted || attempt != _attempt) return;
    final problem = checkServantFile(kind: kind, sizeBytes: m.sizeBytes, durationSec: duration, limits: limits);
    if (problem != null) {
      setState(() {
        _file = null;
        _stage = PublishStage.none;
        _fileError = _problemText(problem, kind, limits);
      });
      return;
    }
    final file = duration == null ? m : m.withDuration(duration);
    setState(() {
      _file = file;
      _stage = PublishStage.uploading;
    });
    try {
      final media = await ref.read(servantRepositoryProvider).uploadMedia(kind, file.path, contentType: file.contentType, onProgress: (p) {
        if (mounted && attempt == _attempt) setState(() => _progress = p);
      });
      if (!mounted || attempt != _attempt) return;
      _applyMedia(media, attempt);
    } catch (e) {
      if (!mounted || attempt != _attempt) return;
      setState(() {
        _stage = PublishStage.failed;
        _fileError = friendlyMessage(e);
      });
    }
  }

  void _applyMedia(ServantMedia media, int attempt) {
    setState(() {
      _media = media;
      _progress = 1;
      _stage = media.failed ? PublishStage.failed : (media.ready ? PublishStage.ready : PublishStage.processing);
      _fileError = media.failed ? (media.error ?? context.l10n.servantErrMediaFailed) : null;
    });
    if (media.status == ServantMediaStatus.processing) {
      _pollTimer?.cancel();
      _pollTimer = Timer(const Duration(seconds: 3), () => _poll(media.id, attempt));
    }
  }

  Future<void> _poll(String id, int attempt) async {
    if (!mounted || attempt != _attempt) return;
    try {
      final media = await ref.read(servantRepositoryProvider).media(id);
      if (!mounted || attempt != _attempt) return;
      _applyMedia(media, attempt);
    } catch (_) {
      // Réseau coupé un instant : on réessaie
      if (mounted && attempt == _attempt) _pollTimer = Timer(const Duration(seconds: 5), () => _poll(id, attempt));
    }
  }

  void _clearFile() {
    _attempt++;
    _pollTimer?.cancel();
    setState(() {
      _file = null;
      _media = null;
      _kind = null;
      _stage = PublishStage.none;
      _fileError = null;
      _progress = 0;
    });
  }

  // ── Pochette ──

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
      _coverRemoved = false;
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

  // ── Envoi du formulaire ──

  String? _validate() {
    final l10n = context.l10n;
    final title = _title.text.trim();
    if (title.length < servantTitleMin) return l10n.servantErrTitle;
    if (!_isEdit && (_media == null || _media!.failed)) return l10n.servantErrNeedFile;
    if (_coverUploading) return l10n.servantErrCoverBusy;
    if (_seriesMode == 'existing' && _seriesId == null) return l10n.servantErrPickSeries;
    if (_seriesMode == 'new' && _newSeriesTitle.text.trim().length < servantTitleMin) return l10n.servantErrSeriesTitle;
    return null;
  }

  Future<void> _submit({required bool publish}) async {
    final l10n = context.l10n;
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(servantRepositoryProvider);
    final router = GoRouter.of(context);
    try {
      String done;
      if (_isEdit) {
        await repo.updateTeaching(
          widget.editId!,
          title: _title.text,
          description: _description.text,
          language: _language,
          themeIds: _themesTouched ? _themeIds.toList() : null,
          coverId: _coverMedia?.id,
          clearCover: _coverRemoved && _coverMedia == null,
          seriesId: _seriesMode == 'existing' ? _seriesId : null,
          clearSeries: _seriesMode == 'none' && _editing?.series != null,
          commentsEnabled: _commentsEnabled,
        );
        done = l10n.servantMessageSaved;
      } else {
        await repo.createTeaching(ServantTeachingInput(
          title: _title.text,
          description: _description.text,
          language: _language,
          themeIds: _themeIds.toList(),
          mediaId: _media!.id,
          coverId: _coverMedia?.id,
          seriesId: _seriesMode == 'existing' ? _seriesId : null,
          newSeries: _seriesMode == 'new' ? NewServantSeries(type: _newType, title: _newSeriesTitle.text, language: _language) : null,
          publish: publish,
          commentsEnabled: _commentsEnabled,
        ));
        done = publish ? (_stage == PublishStage.processing ? l10n.servantPublishedProcessing : l10n.servantPublishedDone) : l10n.servantDraftSaved;
      }
      if (!mounted) return;
      refreshServantSpace(ref);
      showBanner(context, done, kind: BannerKind.success);
      router.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = friendlyMessage(e);
      });
    }
  }

  void _initEdit(ServantTeaching t, List<ThemeInfo> themes) {
    _editInit = true;
    _editing = t;
    _title.text = t.title;
    _description.text = t.description;
    _language = t.language == 'en' ? 'en' : 'fr';
    _commentsEnabled = t.commentsEnabled;
    _seriesMode = t.series == null ? 'none' : 'existing';
    _seriesId = t.series?.id;
    final byName = {for (final th in themes) th.name: th.id};
    for (final n in t.themes) {
      final id = byName[n];
      if (id != null) _themeIds.add(id);
    }
  }

  // ── Interface ──

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final channel = ref.watch(servantChannelProvider);
    final ch = channel.value;
    Widget body;
    if (ch == null) {
      body = PinnedScrollBody(storageKey: 'servant-publish-wait', slivers: [
        SliverToBoxAdapter(
          child: channel.hasError ? ErrorView(error: channel.error!, onRetry: () => ref.invalidate(servantChannelProvider)) : const Padding(padding: EdgeInsets.all(40), child: Center(child: CupertinoActivityIndicator())),
        ),
      ]);
    } else if (!ch.canPublish) {
      body = PinnedScrollBody(storageKey: 'servant-publish-blocked', slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              key: const ValueKey('servant-publish-blocked'),
              padding: const EdgeInsets.all(16),
              decoration: ShapeDecoration(color: context.colors.secondaryBackground, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: context.colors.danger))),
              child: Text(ch.reasonMessage ?? l10n.servantReadOnlyDefault, style: AppText.subheadlineEmphasized.copyWith(height: 1.4)),
            ),
          ),
        ),
      ]);
    } else if (_isEdit && !_editInit) {
      final list = ref.watch(servantMyTeachingsProvider);
      final themes = ref.watch(servantThemesProvider).value ?? const <ThemeInfo>[];
      final t = list.value?.where((x) => x.id == widget.editId).firstOrNull;
      if (t != null && (ref.watch(servantThemesProvider).hasValue || ref.watch(servantThemesProvider).hasError)) {
        _initEdit(t, themes);
        body = _form(ch);
      } else {
        body = PinnedScrollBody(storageKey: 'servant-publish-load', slivers: [
          SliverToBoxAdapter(
            child: list.hasError ? ErrorView(error: list.error!, onRetry: () => ref.invalidate(servantMyTeachingsProvider)) : const Padding(padding: EdgeInsets.all(40), child: Center(child: CupertinoActivityIndicator())),
          ),
        ]);
      }
    } else {
      body = _form(ch);
    }
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Semantics(header: true, child: Text(_isEdit ? l10n.servantEditMessageTitle : l10n.servantPublishMessage, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
      ),
      body: body,
    );
  }

  Widget _form(ServantChannel ch) {
    final c = context.colors;
    final l10n = context.l10n;
    final themes = ref.watch(servantThemesProvider);
    final series = ref.watch(servantMySeriesProvider);
    final fileReady = _isEdit || (_media != null && !_media!.failed);
    // Le formulaire n'apparaît qu'une fois le fichier choisi : une seule chose à faire à la fois
    final showFields = _isEdit || _file != null;
    final scroll = PinnedScrollBody(storageKey: 'servant-publish', slivers: [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!_isEdit) ...[
              ServantFieldLabel(l10n.servantStepFile),
              _fileSection(ch),
            ],
            if (showFields) ...[
              ServantFieldLabel(l10n.servantFieldMessageTitle),
              servantField(context, _title, l10n.servantFieldMessageTitleHint, key: const ValueKey('publish-title'), maxLength: servantTitleMax),
              ServantFieldLabel(l10n.servantFieldMessageDescription),
              servantField(context, _description, l10n.servantFieldMessageDescriptionHint, key: const ValueKey('publish-description'), minLines: 3, maxLength: 5000),
              ServantFieldLabel(l10n.servantFieldLanguage),
              Segmented<String>(key: const ValueKey('publish-language'), value: _language, segments: {'fr': l10n.servantLangFr, 'en': l10n.servantLangEn}, onChanged: (v) => setState(() => _language = v)),
              ServantFieldLabel(l10n.servantFieldThemes(servantThemesMax)),
              _themesPicker(themes),
              ServantFieldLabel(l10n.servantFieldCover),
              _coverSection(),
              ServantFieldLabel(l10n.servantFieldSeries),
              _seriesSection(series),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
                child: Row(children: [
                  Expanded(child: Text(l10n.servantCommentsOn, style: AppText.body)),
                  CupertinoSwitch(key: const ValueKey('publish-comments'), value: _commentsEnabled, onChanged: (v) => setState(() => _commentsEnabled = v)),
                ]),
              ),
              const SizedBox(height: 14),
              // Une seule explication : la conversion pendant le traitement, sinon ce qu'est un brouillon
              if (!_isEdit && _stage == PublishStage.processing)
                Text(l10n.servantProcessingNote, key: const ValueKey('publish-processing-note'), style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4))
              else if (!_isEdit)
                Text(l10n.servantDraftOnlyYou, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
            ],
            const SizedBox(height: 24),
          ]),
        ),
      ),
    ]);
    if (!showFields) return scroll;
    // Barre d'actions toujours visible : plus besoin de descendre jusqu'en bas pour publier
    return Column(children: [
      Expanded(child: scroll),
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
                  child: Semantics(liveRegion: true, child: Text(_error!, key: const ValueKey('publish-error'), style: AppText.footnote.tint(c.danger).copyWith(height: 1.35))),
                ),
              if (_isEdit)
                PrimaryButton(key: const ValueKey('publish-save'), label: l10n.commonSave, loading: _saving, onPressed: () => _submit(publish: false))
              else
                Row(children: [
                  Expanded(flex: 2, child: SecondaryButton(key: const ValueKey('publish-draft'), height: 54, label: l10n.servantDraftShort, onPressed: _saving || !fileReady ? null : () => _submit(publish: false))),
                  const SizedBox(width: 10),
                  Expanded(flex: 3, child: PrimaryButton(key: const ValueKey('publish-now'), label: l10n.servantPublishNow, loading: _saving, onPressed: fileReady ? () => _submit(publish: true) : null)),
                ]),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _fileSection(ServantChannel ch) {
    final c = context.colors;
    final l10n = context.l10n;
    final limits = ch.limits;
    final file = _file;
    if (file == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_fileError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              key: const ValueKey('publish-file-error'),
              padding: const EdgeInsets.all(12),
              decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md, side: BorderSide(color: c.danger))),
              child: Text(_fileError!, style: AppText.subheadlineEmphasized.copyWith(height: 1.35)),
            ),
          ),
        InsetGroup(margin: EdgeInsets.zero, children: [
          InsetRow(key: const ValueKey('publish-pick-audio'), icon: CupertinoIcons.music_note_2, title: l10n.servantPickAudio, subtitle: l10n.servantMaxMinutes(limits.audioMaxMinutes), onTap: () => _choose(ServantMediaKind.audio)),
          InsetRow(key: const ValueKey('publish-pick-video'), icon: CupertinoIcons.videocam_fill, title: l10n.servantPickVideo, subtitle: l10n.servantMaxMinutes(limits.videoMaxMinutes), onTap: () => _choose(ServantMediaKind.video)),
          InsetRow(key: const ValueKey('publish-record-audio'), icon: CupertinoIcons.mic_fill, title: l10n.servantRecordAudio, subtitle: l10n.servantMaxMinutes(limits.audioMaxMinutes), onTap: _record),
        ]),
      ]);
    }
    final status = switch (_stage) {
      PublishStage.measuring => l10n.servantFileChecking,
      PublishStage.uploading => l10n.servantFileUploading((_progress * 100).round()),
      PublishStage.processing => l10n.servantFileProcessing,
      PublishStage.ready => l10n.servantFileReady,
      PublishStage.failed => _fileError ?? l10n.servantErrMediaFailed,
      PublishStage.none => '',
    };
    final bad = _stage == PublishStage.failed;
    return Container(
      key: const ValueKey('publish-file'),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md, side: bad ? BorderSide(color: c.danger) : BorderSide.none)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(_kind == ServantMediaKind.video ? CupertinoIcons.videocam_fill : CupertinoIcons.music_note_2, size: 22, color: c.accentText),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
              Text([if ((file.durationSec ?? 0) > 0) formatDuration(file.durationSec), formatBytes(file.sizeBytes)].join(' · '), style: AppText.footnote.tint(c.secondaryLabel).tabular),
            ]),
          ),
          CupertinoButton(
            key: const ValueKey('publish-change-file'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: _saving ? null : _clearFile,
            child: Text(l10n.servantChangeFile, style: AppText.subheadline.tint(c.accentText)),
          ),
        ]),
        if (_stage == PublishStage.uploading || _stage == PublishStage.measuring) ...[
          const SizedBox(height: 10),
          ThinProgress(value: _stage == PublishStage.uploading ? _progress : 0),
        ],
        const SizedBox(height: 8),
        Text(status, key: const ValueKey('publish-file-status'), style: AppText.footnoteEmphasized.tint(bad ? c.danger : (_stage == PublishStage.ready ? c.accentText : c.secondaryLabel))),
      ]),
    );
  }

  Widget _themesPicker(AsyncValue<List<ThemeInfo>> themes) {
    final c = context.colors;
    return themes.when(
      loading: () => const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Center(child: CupertinoActivityIndicator())),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(servantThemesProvider)),
      data: (list) => Wrap(key: const ValueKey('publish-themes'), spacing: 8, runSpacing: 8, children: [
        for (final t in list)
          // Dans un Wrap, FilterPill s'étire sur toute la largeur : la rangée la garde à sa taille
          Row(mainAxisSize: MainAxisSize.min, children: [
            FilterPill(
              key: ValueKey('publish-theme-${t.slug}'),
              label: t.name,
              selected: _themeIds.contains(t.id),
              onTap: () => setState(() {
                _themesTouched = true;
                if (!_themeIds.remove(t.id) && _themeIds.length < servantThemesMax) _themeIds.add(t.id!);
              }),
            ),
          ]),
        if (list.isEmpty) Text(context.l10n.servantNoThemes, style: AppText.footnote.tint(c.secondaryLabel)),
      ]),
    );
  }

  Widget _coverSection() {
    final c = context.colors;
    final l10n = context.l10n;
    final has = _cover != null || (_isEdit && !_coverRemoved && (_editing?.coverUrl != null));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        if (_cover != null)
          Expanded(child: Text(_cover!.name, key: const ValueKey('publish-cover-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadline))
        else
          Expanded(child: Text(has ? l10n.servantCoverKept : l10n.servantCoverNone, style: AppText.subheadline.tint(c.secondaryLabel))),
        if (_coverUploading) const CupertinoActivityIndicator(),
        CupertinoButton(
          key: const ValueKey('publish-pick-cover'),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(44, 44),
          onPressed: _coverUploading ? null : _pickCover,
          child: Text(has ? l10n.servantChangeFile : l10n.servantAddCover, style: AppText.subheadline.tint(c.accentText)),
        ),
        if (has)
          CupertinoButton(
            key: const ValueKey('publish-remove-cover'),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(44, 44),
            onPressed: () => setState(() {
              _cover = null;
              _coverMedia = null;
              _coverRemoved = true;
            }),
            child: Text(l10n.servantRemove, style: AppText.subheadline.tint(c.danger)),
          ),
      ]),
      if (_coverError != null) Text(_coverError!, key: const ValueKey('publish-cover-error'), style: AppText.footnote.tint(c.danger)),
    ]);
  }

  Widget _seriesSection(AsyncValue<List<ServantSeries>> series) {
    final c = context.colors;
    final l10n = context.l10n;
    final list = series.value ?? const <ServantSeries>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Segmented<String>(
        key: const ValueKey('publish-series-mode'),
        value: _seriesMode,
        segments: {'none': l10n.servantSeriesNone, 'existing': l10n.servantSeriesExisting, 'new': l10n.servantSeriesNew},
        onChanged: (v) => setState(() => _seriesMode = v),
      ),
      if (_seriesMode == 'existing') ...[
        const SizedBox(height: 10),
        if (list.isEmpty)
          Text(l10n.servantSeriesEmptyPick, key: const ValueKey('publish-series-empty'), style: AppText.footnote.tint(c.secondaryLabel))
        else
          InsetGroup(margin: EdgeInsets.zero, children: [
            for (final s in list)
              InsetRow(
                key: ValueKey('publish-series-${s.id}'),
                icon: s.isPodcast ? CupertinoIcons.dot_radiowaves_left_right : CupertinoIcons.square_stack,
                title: s.title,
                subtitle: s.isPodcast ? l10n.servantTabPodcasts : l10n.servantTabSeries,
                chevron: false,
                trailing: _seriesId == s.id ? Icon(CupertinoIcons.checkmark_alt, size: 20, color: c.accentText) : const SizedBox(width: 20),
                onTap: () => setState(() => _seriesId = s.id),
              ),
          ]),
      ],
      if (_seriesMode == 'new') ...[
        const SizedBox(height: 10),
        Segmented<String>(key: const ValueKey('publish-new-type'), value: _newType, segments: {'SERIES': l10n.servantNewKindSeries, 'PODCAST': l10n.servantNewKindPodcast}, onChanged: (v) => setState(() => _newType = v)),
        const SizedBox(height: 10),
        servantField(context, _newSeriesTitle, l10n.servantSeriesTitleHint, key: const ValueKey('publish-new-series-title'), maxLength: 150),
      ],
    ]);
  }
}

/// Feuille d'enregistrement d'un audio : démarrer, arrêter (arrêt automatique à la limite de durée).
class ServantRecordSheet extends ConsumerStatefulWidget {
  const ServantRecordSheet({super.key, required this.maxSec});
  final int maxSec;

  @override
  ConsumerState<ServantRecordSheet> createState() => _ServantRecordSheetState();
}

class _ServantRecordSheetState extends ConsumerState<ServantRecordSheet> {
  VoiceRecorder? _recorder;
  Timer? _timer;
  int _elapsed = 0;
  bool _recording = false;
  bool _starting = false;
  String? _notice;

  @override
  void dispose() {
    _timer?.cancel();
    final r = _recorder;
    if (r != null) {
      if (_recording) unawaited(r.cancel());
      unawaited(r.dispose());
    }
    super.dispose();
  }

  Future<void> _start() async {
    if (_starting || _recording) return;
    setState(() {
      _starting = true;
      _notice = null;
    });
    final r = _recorder = ref.read(voiceRecorderFactoryProvider)();
    try {
      final ok = await r.start();
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _starting = false;
          _notice = context.l10n.testifyRecDenied;
        });
        return;
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _notice = recordingErrorText(context, e);
      });
      return;
    }
    _elapsed = 0;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed++);
      if (_elapsed >= widget.maxSec) unawaited(_stop());
    });
    setState(() {
      _starting = false;
      _recording = true;
    });
  }

  Future<void> _stop() async {
    final r = _recorder;
    if (r == null || !_recording) return;
    _timer?.cancel();
    setState(() => _recording = false);
    try {
      final m = await r.stop();
      if (!mounted) return;
      if (m == null) {
        setState(() => _notice = context.l10n.testifyRecFailed);
        return;
      }
      Navigator.of(context).pop(PickedMedia(path: m.path, name: m.path.split('/').last, sizeBytes: m.sizeBytes, contentType: m.mime, durationSec: m.durationSec));
    } catch (e) {
      if (mounted) setState(() => _notice = recordingErrorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return CupertinoPopupSurface(
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(l10n.servantRecordAudio, textAlign: TextAlign.center, style: AppText.headline),
            const SizedBox(height: 14),
            Text(formatDuration(_elapsed), key: const ValueKey('record-elapsed'), textAlign: TextAlign.center, style: AppText.largeTitle.tabular),
            const SizedBox(height: 4),
            Text(_recording ? l10n.testifyRecording : l10n.servantMaxMinutes((widget.maxSec / 60).round()), textAlign: TextAlign.center, style: AppText.footnote.tint(c.secondaryLabel)),
            if (_notice != null) ...[const SizedBox(height: 8), Text(_notice!, textAlign: TextAlign.center, style: AppText.footnote.tint(c.danger))],
            const SizedBox(height: 16),
            _recording
                ? PrimaryButton(key: const ValueKey('record-stop'), label: l10n.testifyRecStop, icon: CupertinoIcons.stop_fill, color: c.danger, onPressed: _stop)
                : PrimaryButton(key: const ValueKey('record-start'), label: l10n.testifyRecord, icon: CupertinoIcons.mic_fill, loading: _starting, onPressed: _start),
            const SizedBox(height: 8),
            CupertinoButton(onPressed: _recording ? null : () => Navigator.of(context).pop(), child: Text(l10n.commonCancel)),
          ]),
        ),
      ),
    );
  }
}
