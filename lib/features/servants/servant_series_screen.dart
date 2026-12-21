import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/friendly_errors.dart';
import '../../core/api/models.dart' show ThemeInfo;
import '../../core/i18n/i18n.dart';
import '../../core/servants/episode_title.dart';
import '../../core/servants/servant_channel_models.dart';
import '../../core/servants/servant_media_picker.dart';
import '../../core/servants/servant_repository.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'servant_publish_screen.dart' show ServantRecordSheet;
import 'servant_widgets.dart';

/// Où en est le fichier d'un épisode.
enum EpisodeStage { waiting, measuring, uploading, processing, ready, rejected, failed }

/// Nombre d'envois menés en même temps : assez pour avancer vite, sans saturer une connexion mobile.
const _parallelUploads = 2;

/// Un épisode du parcours : son fichier, son envoi, et son brouillon côté serveur dès que le fichier est arrivé.
class _Episode {
  _Episode({required this.key, this.file, this.kind = ServantMediaKind.audio, this.stage = EpisodeStage.waiting, String title = '', String description = ''})
      : title = TextEditingController(text: title),
        description = TextEditingController(text: description),
        savedTitle = title,
        savedDescription = description;

  final String key;
  PickedMedia? file;
  ServantMediaKind kind;
  EpisodeStage stage;
  double progress = 0;
  ServantMedia? media;
  int? durationSec;
  String? error;

  /// Brouillon côté serveur (null tant que le fichier n'est pas arrivé).
  String? teachingId;
  final TextEditingController title;
  final TextEditingController description;
  String savedTitle;
  String savedDescription;
  Timer? debounce;
  bool removed = false;

  /// Un échec d'envoi (réseau) se réessaie ; un fichier refusé ou illisible se remplace.
  bool get retryable => stage == EpisodeStage.failed && (media == null || !media!.failed);
  bool get busy => stage == EpisodeStage.waiting || stage == EpisodeStage.measuring || stage == EpisodeStage.uploading || (teachingId == null && !blocked);
  bool get blocked => stage == EpisodeStage.rejected || stage == EpisodeStage.failed;
  bool get titleOk => title.text.trim().length >= servantTitleMin;
  bool get dirty => title.text.trim() != savedTitle || description.text.trim() != savedDescription;

  void dispose() {
    debounce?.cancel();
    title.dispose();
    description.dispose();
  }
}

/// Parcours « Série ou podcast » : (1) la série, saisie une fois pour tous les épisodes ; (2) les
/// épisodes, ajoutés d'un coup, chacun avec son titre et sa description pendant que les fichiers
/// partent ; (3) vérifier et tout publier. Chaque épisode est enregistré en brouillon dès que son
/// fichier est arrivé : rien n'est perdu si l'app se ferme, la série se reprend depuis Mon espace.
///
/// [seriesId] : compléter une série existante (on arrive directement aux épisodes).
class ServantSeriesScreen extends ConsumerStatefulWidget {
  const ServantSeriesScreen({super.key, this.seriesId, this.type = 'SERIES'});
  final String? seriesId;

  /// `SERIES` | `PODCAST` pour une nouvelle série.
  final String type;

  @override
  ConsumerState<ServantSeriesScreen> createState() => _ServantSeriesScreenState();
}

class _ServantSeriesScreenState extends ConsumerState<ServantSeriesScreen> {
  int _step = 0;
  int _firstStep = 0;

  // ── La série ──
  late String _type = widget.type == 'PODCAST' ? 'PODCAST' : 'SERIES';
  final _title = TextEditingController();
  final _description = TextEditingController();
  late String _language;
  final Set<String> _themeIds = {};
  bool _commentsEnabled = true;
  PickedMedia? _cover;
  ServantMedia? _coverMedia;
  bool _coverUploading = false;
  String? _coverError;
  String? _existingCoverUrl;

  ServantSeries? _series;

  /// Réglages déjà appliqués aux brouillons (pour ne les repatcher que s'ils changent).
  String _appliedSettings = '';

  // ── Les épisodes ──
  /// Épisodes déjà publiés ou archivés de la série (lecture seule ; les nouveaux viennent après).
  List<String> _onlineIds = const [];
  final List<_Episode> _episodes = [];
  int _keySeq = 0;
  Timer? _poll;

  bool _loading = false;
  Object? _loadError;
  bool _saving = false;
  String? _error;

  bool get _isPodcast => _type == 'PODCAST';
  ServantLimits get _limits => ref.read(servantChannelProvider).value?.limits ?? const ServantLimits();
  ServantRepository get _repo => ref.read(servantRepositoryProvider);
  int get _uploadingCount => _episodes.where((e) => e.busy).length;

  @override
  void initState() {
    super.initState();
    _language = ref.read(appLanguageProvider) == 'en' ? 'en' : 'fr';
    if (widget.seriesId != null) {
      _step = _firstStep = 1;
      _loading = true;
      Future.microtask(_loadExisting);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _title.dispose();
    _description.dispose();
    for (final e in _episodes) {
      e.removed = true;
      e.dispose();
    }
    super.dispose();
  }

  String _settingsKey() => '$_language|${(_themeIds.toList()..sort()).join(',')}|$_commentsEnabled';

  // ── Reprise d'une série existante ──

  Future<void> _loadExisting() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final id = widget.seriesId!;
      final results = await Future.wait([_repo.mySeries(), _repo.seriesEpisodes(id), _repo.themes()]);
      if (!mounted) return;
      final series = (results[0] as List<ServantSeries>).where((s) => s.id == id).firstOrNull;
      if (series == null) throw StateError('series');
      final episodes = results[1] as List<ServantTeaching>;
      final themes = results[2] as List<ThemeInfo>;
      _series = series;
      _type = series.type;
      _title.text = series.title;
      _description.text = series.description;
      _existingCoverUrl = series.coverUrl;
      if (series.language == 'en' || series.language == 'fr') _language = series.language!;
      final model = episodes.firstOrNull;
      if (model != null) {
        _language = model.language == 'en' ? 'en' : 'fr';
        _commentsEnabled = model.commentsEnabled;
        final byName = {for (final t in themes) t.name: t.id};
        for (final n in model.themes) {
          final tid = byName[n];
          if (tid != null) _themeIds.add(tid);
        }
      }
      _appliedSettings = _settingsKey();
      _onlineIds = [for (final t in episodes) if (!t.isDraft) t.id];
      for (final t in episodes.where((t) => t.isDraft)) {
        final m = t.media;
        final ep = _Episode(
          key: 'e${_keySeq++}',
          kind: m?.kind ?? ServantMediaKind.audio,
          title: t.title,
          description: t.description,
          stage: m == null || m.failed ? EpisodeStage.failed : (m.ready ? EpisodeStage.ready : EpisodeStage.processing),
        )
          ..teachingId = t.id
          ..media = m
          ..durationSec = m?.durationSec
          ..progress = 1;
        if (m == null || m.failed) ep.error = m?.error ?? context.l10n.servantErrMediaFailed;
        _episodes.add(ep);
      }
      setState(() => _loading = false);
      _syncPolling();
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = e;
        });
      }
    }
  }

  // ── Étape 1 : la série ──

  Future<void> _pickCover() async {
    final l10n = context.l10n;
    final m = await ref.read(servantMediaPickerProvider).pick(ServantMediaKind.image);
    if (m == null || !mounted) return;
    if (m.sizeBytes > _limits.imageMaxBytes) {
      setState(() => _coverError = l10n.servantErrTooHeavy(formatBytes(_limits.imageMaxBytes)));
      return;
    }
    setState(() {
      _cover = m;
      _coverMedia = null;
      _coverError = null;
      _coverUploading = true;
    });
    try {
      final media = await _repo.uploadMedia(ServantMediaKind.image, m.path, contentType: m.contentType);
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

  /// Crée la série (ou enregistre ses changements), puis applique langue, thèmes et commentaires aux
  /// brouillons déjà créés s'ils ont changé.
  Future<bool> _saveSeries() async {
    final l10n = context.l10n;
    if (_title.text.trim().length < servantTitleMin) {
      setState(() => _error = l10n.servantErrSeriesTitle);
      return false;
    }
    if (_coverUploading) {
      setState(() => _error = l10n.servantErrCoverBusy);
      return false;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final s = _series;
      if (s == null) {
        _series = await _repo.createSeries(type: _type, title: _title.text, description: _description.text, language: _language, coverId: _coverMedia?.id);
        _appliedSettings = _settingsKey();
      } else {
        final changed = s.title != _title.text.trim() || s.description != _description.text.trim() || _coverMedia != null || s.language != _language;
        if (changed) {
          _series = await _repo.updateSeries(s.id, title: _title.text, description: _description.text, language: _language, coverId: _coverMedia?.id);
        }
        final settings = _settingsKey();
        if (settings != _appliedSettings) {
          for (final e in _episodes.where((e) => e.teachingId != null)) {
            await _repo.updateTeaching(e.teachingId!, language: _language, themeIds: _themeIds.toList(), commentsEnabled: _commentsEnabled);
          }
          _appliedSettings = settings;
        }
      }
      if (!mounted) return false;
      setState(() => _saving = false);
      ref.invalidate(servantMySeriesProvider);
      return true;
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyMessage(e);
        });
      }
      return false;
    }
  }

  // ── Étape 2 : les épisodes ──

  Future<void> _addFiles(ServantMediaKind kind) async {
    final picked = await ref.read(servantMediaPickerProvider).pickMany(kind);
    if (picked.isEmpty || !mounted) return;
    _addPicked(kind, picked);
  }

  Future<void> _record() async {
    final m = await showCupertinoModalPopup<PickedMedia>(
      context: context,
      useRootNavigator: true,
      builder: (_) => ServantRecordSheet(maxSec: _limits.audioMaxSec),
    );
    if (m == null || !mounted) return;
    _addPicked(ServantMediaKind.audio, [m]);
  }

  /// Ajoute les fichiers dans l'ordre de leurs numéros (« 01 », « Épisode 2 »…) puis de leurs noms.
  void _addPicked(ServantMediaKind kind, List<PickedMedia> picked) {
    final parsed = [for (final p in picked) (file: p, info: titleFromFileName(p.name))];
    parsed.sort((a, b) {
      final na = a.info.number, nb = b.info.number;
      if (na != null && nb != null && na != nb) return na.compareTo(nb);
      return naturalCompare(a.file.name, b.file.name);
    });
    setState(() {
      _error = null;
      for (final p in parsed) {
        _episodes.add(_Episode(key: 'e${_keySeq++}', file: p.file, kind: kind, title: p.info.title)..savedTitle = '');
      }
    });
    _pump();
  }

  /// Lance les envois en attente, deux à la fois.
  void _pump() {
    final active = _episodes.where((e) => e.stage == EpisodeStage.measuring || e.stage == EpisodeStage.uploading).length;
    var free = _parallelUploads - active;
    for (final e in _episodes) {
      if (free <= 0) break;
      if (e.stage == EpisodeStage.waiting) {
        free--;
        unawaited(_process(e));
      }
    }
  }

  String _problemText(ServantFileProblem p, ServantMediaKind kind) {
    final l10n = context.l10n;
    return switch (p) {
      ServantFileProblem.tooHeavy => l10n.servantErrTooHeavy(formatBytes(_limits.maxBytes(kind))),
      ServantFileProblem.unreadable => l10n.servantErrUnreadable,
      ServantFileProblem.tooLong => kind == ServantMediaKind.video ? l10n.servantErrVideoTooLong(_limits.videoMaxMinutes) : l10n.servantErrAudioTooLong(_limits.audioMaxMinutes),
    };
  }

  /// Contrôle local (taille, durée), envoi avec progression, puis brouillon côté serveur.
  Future<void> _process(_Episode e) async {
    final file = e.file;
    if (e.media == null && file != null) {
      setState(() {
        e.stage = EpisodeStage.measuring;
        e.error = null;
      });
      final duration = file.durationSec ?? await ref.read(servantMediaPickerProvider).durationSec(file.path);
      if (!mounted || e.removed) return;
      final problem = checkServantFile(kind: e.kind, sizeBytes: file.sizeBytes, durationSec: duration, limits: _limits);
      if (problem != null) {
        setState(() {
          e.stage = EpisodeStage.rejected;
          e.error = _problemText(problem, e.kind);
        });
        _pump();
        return;
      }
      e.durationSec = duration;
      setState(() => e.stage = EpisodeStage.uploading);
      try {
        final media = await _repo.uploadMedia(e.kind, file.path, contentType: file.contentType, onProgress: (p) {
          if (mounted && !e.removed) setState(() => e.progress = p);
        });
        if (!mounted || e.removed) return;
        _applyMedia(e, media);
      } catch (err) {
        if (mounted && !e.removed) {
          setState(() {
            e.stage = EpisodeStage.failed;
            e.error = friendlyMessage(err);
          });
        }
        _pump();
        return;
      }
    }
    _pump();
    if (e.media != null && !e.media!.failed) await _ensureDraft(e);
  }

  void _applyMedia(_Episode e, ServantMedia media) {
    setState(() {
      e.media = media;
      e.progress = 1;
      e.durationSec = media.durationSec ?? e.durationSec;
      e.stage = media.failed ? EpisodeStage.failed : (media.ready ? EpisodeStage.ready : EpisodeStage.processing);
      e.error = media.failed ? (media.error ?? context.l10n.servantErrMediaFailed) : null;
    });
    _syncPolling();
  }

  /// Le brouillon de l'épisode, créé dès que son fichier est arrivé. Sans titre encore, il prend
  /// « Épisode N » côté serveur ; la pastille « À compléter » reste affichée jusqu'à ce qu'il en ait un.
  Future<void> _ensureDraft(_Episode e) async {
    final series = _series;
    if (series == null || e.teachingId != null || e.removed) return;
    final title = e.titleOk ? e.title.text.trim() : context.l10n.sbatchEpisodeN(_onlineIds.length + _episodes.indexOf(e) + 1);
    final description = e.description.text.trim();
    try {
      final t = await _repo.createTeaching(ServantTeachingInput(
        title: title,
        description: description,
        language: _language,
        themeIds: _themeIds.toList(),
        mediaId: e.media!.id,
        seriesId: series.id,
        publish: false,
        commentsEnabled: _commentsEnabled,
      ));
      if (e.removed) {
        // Retiré pendant la création : le brouillon part aussi
        unawaited(_repo.deleteTeaching(t.id).catchError((_) {}));
        return;
      }
      if (!mounted) return;
      setState(() {
        e.teachingId = t.id;
        e.savedTitle = e.titleOk ? title : '';
        e.savedDescription = description;
        if (e.stage == EpisodeStage.failed && e.media != null && !e.media!.failed) e.stage = e.media!.ready ? EpisodeStage.ready : EpisodeStage.processing;
      });
      if (e.dirty) _scheduleSync(e, immediate: true);
    } catch (err) {
      if (mounted && !e.removed) {
        setState(() {
          e.stage = EpisodeStage.failed;
          e.error = friendlyMessage(err);
        });
      }
    }
  }

  void _retry(_Episode e) {
    setState(() {
      e.error = null;
      if (e.media != null) {
        e.stage = e.media!.ready ? EpisodeStage.ready : EpisodeStage.processing;
      } else {
        e.stage = EpisodeStage.waiting;
        e.progress = 0;
      }
    });
    if (e.media != null) {
      unawaited(_ensureDraft(e));
    } else {
      _pump();
    }
  }

  /// Tant qu'un fichier est en conversion, on suit son état.
  void _syncPolling() {
    final any = _episodes.any((e) => e.stage == EpisodeStage.processing && e.media != null);
    if (any && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 4), (_) => _pollMedia());
    } else if (!any) {
      _poll?.cancel();
      _poll = null;
    }
  }

  Future<void> _pollMedia() async {
    for (final e in [..._episodes]) {
      if (e.stage != EpisodeStage.processing || e.media == null) continue;
      try {
        final m = await _repo.media(e.media!.id);
        if (!mounted || e.removed) return;
        if (m.status != e.media!.status) _applyMedia(e, m);
      } catch (_) {
        // Réseau coupé un instant : on réessaie au prochain tour
      }
    }
    if (mounted) _syncPolling();
  }

  /// Titre et description enregistrés peu après la saisie (et tout de suite avant de changer d'étape).
  void _scheduleSync(_Episode e, {bool immediate = false}) {
    e.debounce?.cancel();
    if (immediate) {
      unawaited(_sync(e));
    } else {
      e.debounce = Timer(const Duration(milliseconds: 1200), () => _sync(e));
    }
  }

  Future<void> _sync(_Episode e) async {
    e.debounce?.cancel();
    final id = e.teachingId;
    if (id == null || e.removed || !e.dirty) return;
    final title = e.title.text.trim();
    final description = e.description.text.trim();
    final sendTitle = e.titleOk && title != e.savedTitle;
    final sendDescription = description != e.savedDescription;
    if (!sendTitle && !sendDescription) return;
    try {
      await _repo.updateTeaching(id, title: sendTitle ? title : null, description: sendDescription ? description : null);
      if (sendTitle) e.savedTitle = title;
      if (sendDescription) e.savedDescription = description;
    } catch (_) {
      // Réessayé à la prochaine saisie ou avant publication
    }
  }

  Future<void> _flushTexts() async {
    for (final e in [..._episodes]) {
      if (e.teachingId != null && e.dirty) await _sync(e);
    }
  }

  Future<void> _remove(_Episode e) async {
    final l10n = context.l10n;
    final label = e.title.text.trim().isEmpty ? l10n.sbatchEpisodeN(_onlineIds.length + _episodes.indexOf(e) + 1) : e.title.text.trim();
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: Text(l10n.sbatchRemoveTitle),
        content: Text(l10n.sbatchRemoveBody(label)),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
          CupertinoDialogAction(key: const ValueKey('sbatch-remove-confirm'), isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(l10n.sbatchRemove)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    e.removed = true;
    final id = e.teachingId;
    setState(() => _episodes.remove(e));
    _syncPolling();
    _pump();
    if (id != null) {
      try {
        await _repo.deleteTeaching(id);
      } catch (err) {
        if (mounted) showBanner(context, friendlyMessage(err));
      }
    }
    e.dispose();
  }

  // ── Étape 3 : vérifier et publier ──

  /// Ce qui empêche de publier, dans l'ordre où le serviteur doit le régler.
  String? _blocker() {
    final l10n = context.l10n;
    if (_episodes.isEmpty) return l10n.sbatchErrNoEpisode;
    for (var i = 0; i < _episodes.length; i++) {
      final e = _episodes[i];
      if (e.blocked) return l10n.sbatchErrFailed(_onlineIds.length + i + 1);
    }
    final busy = _uploadingCount;
    if (busy > 0) return l10n.sbatchErrUploading(busy);
    for (var i = 0; i < _episodes.length; i++) {
      if (!_episodes[i].titleOk) return l10n.sbatchErrNoTitle(_onlineIds.length + i + 1);
    }
    return null;
  }

  /// Range les épisodes dans l'ordre choisi : ceux déjà en ligne d'abord, puis les nouveaux. Un
  /// épisode inconnu (ajouté depuis un autre appareil) garde sa place, à la fin.
  Future<void> _saveOrder() async {
    final series = _series;
    if (series == null) return;
    final local = [..._onlineIds, for (final e in _episodes) ?e.teachingId];
    if (local.isEmpty) return;
    final server = await _repo.seriesEpisodes(series.id);
    final known = local.toSet();
    final ids = [for (final id in local) if (server.any((t) => t.id == id)) id, for (final t in server) if (!known.contains(t.id)) t.id];
    if (ids.isNotEmpty) await _repo.reorderEpisodes(series.id, ids);
  }

  Future<void> _finish({required bool publish}) async {
    final l10n = context.l10n;
    if (publish) {
      final problem = _blocker();
      if (problem != null) {
        setState(() => _error = problem);
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final router = GoRouter.of(context);
    try {
      await _flushTexts();
      await _saveOrder();
      String done = l10n.sbatchDraftKept;
      if (publish) {
        final ids = [for (final e in _episodes) e.teachingId!];
        final n = await _repo.publishSeries(_series!.id, teachingIds: ids);
        final processing = _episodes.any((e) => e.stage == EpisodeStage.processing);
        done = processing ? l10n.sbatchPublishedProcessing : l10n.sbatchPublished(n);
      }
      if (!mounted) return;
      refreshServantSpace(ref);
      showBanner(context, done, kind: BannerKind.success);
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

  // ── Navigation ──

  Future<void> _next() async {
    FocusScope.of(context).unfocus();
    if (_step == 0) {
      if (await _saveSeries() && mounted) setState(() => _step = 1);
    } else if (_step == 1) {
      if (_episodes.isEmpty) {
        setState(() => _error = context.l10n.sbatchErrNoEpisode);
        return;
      }
      unawaited(_flushTexts());
      setState(() {
        _error = null;
        _step = 2;
      });
    }
  }

  void _back() {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _step = _step - 1;
    });
  }

  /// Retour : étape précédente ; quitter pendant un envoi demande confirmation.
  Future<void> _onPopBlocked() async {
    if (_step > _firstStep) {
      _back();
      return;
    }
    final l10n = context.l10n;
    final router = GoRouter.of(context);
    final leave = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: Text(l10n.sbatchLeaveTitle),
        content: Text(l10n.sbatchLeaveBody),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(l10n.sbatchLeaveStay)),
          CupertinoDialogAction(key: const ValueKey('sbatch-leave'), isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(l10n.sbatchLeaveConfirm)),
        ],
      ),
    );
    if (leave == true && mounted) {
      await _flushTexts();
      if (mounted) refreshServantSpace(ref);
      router.pop();
    }
  }

  // ── Interface ──

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final channel = ref.watch(servantChannelProvider);
    final ch = channel.value;
    final canPop = _step == _firstStep && _uploadingCount == 0;
    final title = widget.seriesId != null ? l10n.sbatchAddTitle : (_isPodcast ? l10n.sbatchNewPodcastTitle : l10n.sbatchNewSeriesTitle);
    final stepLabels = [_isPodcast ? l10n.sbatchStepPodcast : l10n.sbatchStepSeries, l10n.sbatchStepEpisodes, l10n.sbatchStepReview];
    Widget body;
    if (ch == null) {
      body = _centered(channel.hasError ? ErrorView(error: channel.error!, onRetry: () => ref.invalidate(servantChannelProvider)) : null);
    } else if (!ch.canPublish) {
      body = _centered(Text(ch.reasonMessage ?? l10n.servantReadOnlyDefault, style: AppText.subheadlineEmphasized.copyWith(height: 1.4)));
    } else if (_loading) {
      body = _centered(null);
    } else if (_loadError != null) {
      body = _centered(ErrorView(error: _loadError!, onRetry: _loadExisting));
    } else {
      body = switch (_step) { 0 => _seriesStep(), 1 => _episodesStep(), _ => _reviewStep() };
    }
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_onPopBlocked());
      },
      child: FixedHeaderPage(
        header: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
            const SizedBox(height: 4),
            Text(l10n.sbatchStepOf(_step + 1, stepLabels[_step]), key: const ValueKey('sbatch-step'), style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
            const SizedBox(height: 8),
            Row(children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 4,
                    decoration: ShapeDecoration(color: i <= _step ? context.colors.accent : context.colors.separator, shape: AppRadius.shape(2)),
                  ),
                ),
              ],
            ]),
          ]),
        ),
        body: body,
      ),
    );
  }

  Widget _centered(Widget? child) => PinnedScrollBody(storageKey: 'sbatch-wait', slivers: [
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(24), child: Center(child: child ?? const CupertinoActivityIndicator()))),
      ]);

  /// Page d'une étape : contenu défilant et barre d'actions fixée en bas.
  Widget _stepPage({required String storageKey, required List<Widget> slivers, required Widget actions}) {
    final c = context.colors;
    return Column(children: [
      Expanded(child: PinnedScrollBody(storageKey: storageKey, slivers: [...slivers, const SliverToBoxAdapter(child: SizedBox(height: 24))])),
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
                  child: Semantics(liveRegion: true, child: Text(_error!, key: const ValueKey('sbatch-error'), style: AppText.footnote.tint(c.danger).copyWith(height: 1.35))),
                ),
              actions,
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _intro(String text) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(text, style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.4)),
      );

  Widget _seriesStep() {
    final l10n = context.l10n;
    final c = context.colors;
    final themes = ref.watch(servantThemesProvider);
    return _stepPage(
      storageKey: 'sbatch-series',
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _intro(l10n.sbatchSeriesIntro),
              if (_series == null) ...[
                ServantFieldLabel(l10n.sbatchKind),
                Segmented<String>(
                  key: const ValueKey('sbatch-type'),
                  value: _type,
                  segments: {'SERIES': l10n.servantNewKindSeries, 'PODCAST': l10n.servantNewKindPodcast},
                  onChanged: (v) => setState(() => _type = v),
                ),
              ],
              ServantFieldLabel(l10n.sbatchFieldTitle),
              servantField(context, _title, _isPodcast ? l10n.sbatchTitleHintPodcast : l10n.sbatchTitleHintSeries, key: const ValueKey('sbatch-title'), maxLength: 150),
              ServantFieldLabel(l10n.sbatchFieldDescription),
              servantField(context, _description, l10n.sbatchDescriptionHint, key: const ValueKey('sbatch-description'), minLines: 3, maxLength: 2000),
              ServantFieldLabel(l10n.servantFieldCover),
              _coverRow(),
              ServantFieldLabel(l10n.servantFieldLanguage),
              Segmented<String>(key: const ValueKey('sbatch-language'), value: _language, segments: {'fr': l10n.servantLangFr, 'en': l10n.servantLangEn}, onChanged: (v) => setState(() => _language = v)),
              ServantFieldLabel(l10n.servantFieldThemes(servantThemesMax)),
              themes.when(
                loading: () => const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Center(child: CupertinoActivityIndicator())),
                error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(servantThemesProvider)),
                data: (list) => Wrap(key: const ValueKey('sbatch-themes'), spacing: 8, runSpacing: 8, children: [
                  for (final t in list)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      FilterPill(
                        key: ValueKey('sbatch-theme-${t.slug}'),
                        label: t.name,
                        selected: _themeIds.contains(t.id),
                        onTap: () => setState(() {
                          if (!_themeIds.remove(t.id) && _themeIds.length < servantThemesMax) _themeIds.add(t.id!);
                        }),
                      ),
                    ]),
                  if (list.isEmpty) Text(l10n.servantNoThemes, style: AppText.footnote.tint(c.secondaryLabel)),
                ]),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
                child: Row(children: [
                  Expanded(child: Text(l10n.servantCommentsOn, style: AppText.body)),
                  CupertinoSwitch(key: const ValueKey('sbatch-comments'), value: _commentsEnabled, onChanged: (v) => setState(() => _commentsEnabled = v)),
                ]),
              ),
            ]),
          ),
        ),
      ],
      actions: PrimaryButton(key: const ValueKey('sbatch-next'), label: l10n.sbatchNextEpisodes, icon: CupertinoIcons.arrow_right, loading: _saving, onPressed: _next),
    );
  }

  Widget _coverRow() {
    final c = context.colors;
    final l10n = context.l10n;
    final has = _cover != null || _existingCoverUrl != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Text(
            _cover?.name ?? (has ? l10n.servantCoverKept : l10n.sbatchCoverNone),
            key: const ValueKey('sbatch-cover-name'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.subheadline.tint(_cover != null ? c.label : c.secondaryLabel),
          ),
        ),
        if (_coverUploading) const CupertinoActivityIndicator(),
        CupertinoButton(
          key: const ValueKey('sbatch-pick-cover'),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(44, 44),
          onPressed: _coverUploading ? null : _pickCover,
          child: Text(has ? l10n.servantChangeFile : l10n.servantAddCover, style: AppText.subheadline.tint(c.accentText)),
        ),
      ]),
      if (_coverError != null) Text(_coverError!, style: AppText.footnote.tint(c.danger)),
    ]);
  }

  Widget _episodesStep() {
    final l10n = context.l10n;
    final c = context.colors;
    final limits = _limits;
    final addButtons = InsetGroup(margin: EdgeInsets.zero, children: [
      InsetRow(key: const ValueKey('sbatch-add-audio'), icon: CupertinoIcons.music_note_2, title: l10n.sbatchAddAudios, subtitle: l10n.servantMaxMinutes(limits.audioMaxMinutes), onTap: () => _addFiles(ServantMediaKind.audio)),
      InsetRow(key: const ValueKey('sbatch-add-video'), icon: CupertinoIcons.videocam_fill, title: l10n.sbatchAddVideos, subtitle: l10n.servantMaxMinutes(limits.videoMaxMinutes), onTap: () => _addFiles(ServantMediaKind.video)),
      InsetRow(key: const ValueKey('sbatch-record'), icon: CupertinoIcons.mic_fill, title: l10n.servantRecordAudio, subtitle: l10n.servantMaxMinutes(limits.audioMaxMinutes), onTap: _record),
    ]);
    return _stepPage(
      storageKey: 'sbatch-episodes',
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(_title.text.trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.headline),
              _intro(l10n.sbatchEpisodesIntro),
              if (_onlineIds.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(l10n.sbatchOnline(_onlineIds.length), key: const ValueKey('sbatch-online'), style: AppText.footnoteEmphasized.tint(c.secondaryLabel)),
              ],
              if (_episodes.isEmpty) ...[const SizedBox(height: 14), addButtons],
              if (_episodes.length > 1) ...[
                const SizedBox(height: 10),
                Text(l10n.sbatchDragHint, style: AppText.footnote.tint(c.secondaryLabel)),
              ],
            ]),
          ),
        ),
        SliverReorderableList(
          itemCount: _episodes.length,
          onReorder: (from, to) => setState(() {
            if (to > from) to--;
            _episodes.insert(to, _episodes.removeAt(from));
          }),
          proxyDecorator: (child, _, _) => DecoratedBox(
            decoration: BoxDecoration(boxShadow: [BoxShadow(color: c.label.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6))]),
            child: child,
          ),
          itemBuilder: (_, i) {
            final e = _episodes[i];
            return Padding(key: ValueKey(e.key), padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: _episodeCard(e, i));
          },
        ),
        if (_episodes.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ServantFieldLabel(l10n.sbatchAddMore),
                addButtons,
              ]),
            ),
          ),
      ],
      actions: Row(children: [
        if (_firstStep == 0) ...[
          Expanded(flex: 2, child: SecondaryButton(key: const ValueKey('sbatch-back'), height: 54, label: l10n.sbatchBack, onPressed: _saving ? null : _back)),
          const SizedBox(width: 10),
        ],
        Expanded(flex: 3, child: PrimaryButton(key: const ValueKey('sbatch-next'), label: l10n.sbatchNextReview, icon: CupertinoIcons.arrow_right, onPressed: _episodes.isEmpty ? null : _next)),
      ]),
    );
  }

  Widget _episodeCard(_Episode e, int i) {
    final c = context.colors;
    final l10n = context.l10n;
    final n = _onlineIds.length + i + 1;
    final bad = e.blocked;
    final status = switch (e.stage) {
      EpisodeStage.waiting => l10n.sbatchWaiting,
      EpisodeStage.measuring => l10n.servantFileChecking,
      EpisodeStage.uploading => l10n.servantFileUploading((e.progress * 100).round()),
      EpisodeStage.processing => e.teachingId == null ? l10n.servantFileProcessing : l10n.sbatchSavedProcessing,
      EpisodeStage.ready => e.teachingId == null ? l10n.servantFileReady : l10n.sbatchSaved,
      EpisodeStage.rejected || EpisodeStage.failed => e.error ?? l10n.servantErrMediaFailed,
    };
    final meta = [if ((e.durationSec ?? 0) > 0) formatDuration(e.durationSec), if (e.file != null) formatBytes(e.file!.sizeBytes)].join(' · ');
    return Container(
      key: ValueKey('sbatch-episode-$i'),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 14),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg, side: bad ? BorderSide(color: c.danger) : BorderSide.none)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(e.kind == ServantMediaKind.video ? CupertinoIcons.videocam_fill : CupertinoIcons.music_note_2, size: 18, color: c.accentText),
          const SizedBox(width: 8),
          // Un seul bloc qui se raccourcit : jamais de débordement, même avec un grand texte
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: l10n.sbatchEpisodeN(n), style: AppText.subheadlineEmphasized),
                if (meta.isNotEmpty) TextSpan(text: '  $meta', style: AppText.footnote.tint(c.secondaryLabel).tabular),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          if (!e.titleOk && !bad)
            Container(
              key: ValueKey('sbatch-todo-$i'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: ShapeDecoration(color: c.accentSoft, shape: const StadiumBorder()),
              child: Text(l10n.sbatchToComplete, style: AppText.caption1.copyWith(fontWeight: FontWeight.w600).tint(c.accentText)),
            ),
          ReorderableDragStartListener(
            index: i,
            child: Semantics(
              label: l10n.sbatchDragHint,
              child: SizedBox(width: 44, height: 40, child: Icon(CupertinoIcons.line_horizontal_3, size: 22, color: c.secondaryLabel)),
            ),
          ),
        ]),
        if (e.stage == EpisodeStage.uploading || e.stage == EpisodeStage.measuring) ...[
          const SizedBox(height: 6),
          Padding(padding: const EdgeInsets.only(right: 8), child: ThinProgress(value: e.stage == EpisodeStage.uploading ? e.progress : 0)),
        ],
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Text(status, key: ValueKey('sbatch-status-$i'), style: AppText.footnoteEmphasized.tint(bad ? c.danger : (e.teachingId != null ? c.accentText : c.secondaryLabel))),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            servantField(context, e.title, l10n.sbatchEpisodeTitleHint, key: ValueKey('sbatch-ep-title-$i'), maxLength: servantTitleMax, onChanged: (_) {
              setState(() {});
              _scheduleSync(e);
            }),
            const SizedBox(height: 8),
            servantField(context, e.description, l10n.sbatchEpisodeDescHint, key: ValueKey('sbatch-ep-desc-$i'), minLines: 2, maxLength: 5000, onChanged: (_) => _scheduleSync(e)),
          ]),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (e.retryable)
            CupertinoButton(
              key: ValueKey('sbatch-retry-$i'),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(44, 40),
              onPressed: () => _retry(e),
              child: Text(l10n.sbatchRetry, style: AppText.subheadline.tint(c.accentText)),
            ),
          CupertinoButton(
            key: ValueKey('sbatch-remove-$i'),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(44, 40),
            onPressed: _saving ? null : () => _remove(e),
            child: Text(l10n.sbatchRemove, style: AppText.subheadline.tint(c.danger)),
          ),
        ]),
      ]),
    );
  }

  Widget _reviewStep() {
    final l10n = context.l10n;
    final c = context.colors;
    final total = _episodes.fold<int>(0, (s, e) => s + (e.durationSec ?? 0));
    final blocker = _blocker();
    return _stepPage(
      storageKey: 'sbatch-review',
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _intro(l10n.sbatchReviewIntro),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
                child: Row(children: [
                  Cover(seed: _series?.id ?? 'new', imageUrl: _series?.coverUrl ?? _existingCoverUrl, size: 56, radius: 8, label: null),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_isPodcast ? l10n.servantNewKindPodcast : l10n.servantNewKindSeries, style: AppText.footnote.tint(c.secondaryLabel)),
                      Text(_title.text.trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.headline),
                      Text(l10n.sbatchSummary(_episodes.length, total > 0 ? formatDuration(total) : '—'), key: const ValueKey('sbatch-summary'), style: AppText.footnote.tint(c.secondaryLabel)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              InsetGroup(key: const ValueKey('sbatch-review-list'), margin: EdgeInsets.zero, children: [
                for (var i = 0; i < _episodes.length; i++)
                  InsetRow(
                    key: ValueKey('sbatch-review-$i'),
                    icon: _episodes[i].kind == ServantMediaKind.video ? CupertinoIcons.videocam_fill : CupertinoIcons.music_note_2,
                    title: _episodes[i].titleOk ? _episodes[i].title.text.trim() : l10n.sbatchNoTitle,
                    subtitle: [
                      l10n.sbatchEpisodeN(_onlineIds.length + i + 1),
                      if ((_episodes[i].durationSec ?? 0) > 0) formatDuration(_episodes[i].durationSec),
                      if (_episodes[i].description.text.trim().isEmpty) l10n.sbatchNoDescription,
                    ].join(' · '),
                    chevron: false,
                    trailing: _episodes[i].blocked || !_episodes[i].titleOk
                        ? Icon(CupertinoIcons.exclamationmark_circle_fill, size: 20, color: c.danger)
                        : (_episodes[i].busy ? const CupertinoActivityIndicator() : Icon(CupertinoIcons.checkmark_alt, size: 20, color: c.accentText)),
                    onTap: () => setState(() {
                      _error = null;
                      _step = 1;
                    }),
                  ),
              ]),
              if (blocker != null) ...[
                const SizedBox(height: 12),
                Text(blocker, key: const ValueKey('sbatch-blocker'), style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
              ],
            ]),
          ),
        ),
      ],
      actions: Row(children: [
        Expanded(flex: 2, child: SecondaryButton(key: const ValueKey('sbatch-draft'), height: 54, label: l10n.sbatchKeepDraft, onPressed: _saving ? null : () => _finish(publish: false))),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: PrimaryButton(key: const ValueKey('sbatch-publish'), label: l10n.sbatchPublishAll(_episodes.length), loading: _saving, onPressed: blocker == null ? () => _finish(publish: true) : null),
        ),
      ]),
    );
  }
}
