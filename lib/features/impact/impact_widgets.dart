import 'dart:async' show unawaited;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/spinner.dart';
import '../../core/api/api_client.dart' show ApiException;
import '../../core/api/impact.dart';
import '../../core/api/models.dart';
import '../../core/player/playback_sync.dart';
import '../../core/testimony/recording.dart';
import '../../core/i18n/i18n.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/motion.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../common/teaching_tiles.dart';
import 'testify_media_panels.dart';
import 'testify_prompt.dart' show formatIcon;
import 'testimony_media_view.dart';

// « Ce message m'a aidé » : bouton, feuille de réponse, section des témoignages et cartes de
// l'accueil. Ton doux, jamais de rouge.

/// Icône de « m'a aidé » (étincelles).
const helpedIcon = CupertinoIcons.sparkles;

/// Touche « Ce message m'a aidé » : connexion demandée à l'invité (flux existant), puis la feuille.
Future<void> openHelped(BuildContext context, WidgetRef ref, Teaching t) async {
  Haptics.light();
  if (!await requireLogin(context, ref, reason: context.l10n.impactLoginReason)) return;
  if (!context.mounted) return;
  await showHelpedSheet(context, t);
}

/// Bouton du lecteur audio (icône + nombre dessous, comme J'aime et Commentaires).
class HelpedButton extends ConsumerWidget {
  const HelpedButton({super.key, required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = watchImpact(ref, teaching);
    final helped = s.helped;
    return Semantics(
      button: true,
      toggled: helped,
      label: helpedLabel(s.helpedCount),
      excludeSemantics: true,
      child: CupertinoButton(
        key: const ValueKey('helped-button'),
        padding: const EdgeInsets.only(left: 4),
        minimumSize: const Size(44, 44),
        onPressed: () => openHelped(context, ref, teaching),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(helpedIcon, size: 24, color: helped ? c.accentText : c.label),
          if (s.helpedCount > 0)
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Text(formatCount(s.helpedCount),
                  style: AppText.caption2Emphasized.tint(helped ? c.accentText : c.secondaryLabel).tabular),
            ),
        ]),
      ),
    );
  }
}

/// Pastille du lecteur vidéo (même forme que J'aime, Partager…).
class HelpedPill extends ConsumerWidget {
  const HelpedPill({super.key, required this.teaching, required this.builder});
  final Teaching teaching;

  /// Construit la pastille du lecteur (évite une dépendance circulaire avec le lecteur vidéo).
  final Widget Function({required IconData icon, required int count, required bool active, required String semanticLabel, required VoidCallback onPressed})
      builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = watchImpact(ref, teaching);
    return builder(
      icon: helpedIcon,
      count: s.helpedCount,
      active: s.helped,
      semanticLabel: helpedLabel(s.helpedCount),
      onPressed: () => openHelped(context, ref, teaching),
    );
  }
}

// ── Feuille « Qu'est-ce que ce message a fait pour vous ? » ─────────────────────────

/// Ouvre la feuille d'un message, ou d'une série ([seriesId]) : [format] choisit l'onglet de départ.
Future<void> showHelpedSheet(BuildContext context, Teaching? t,
        {TestimonyFormat format = TestimonyFormat.text, String? seriesId, String? seriesTitle}) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colors.secondaryBackground,
      barrierColor: AppColors.barrierStrong,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
      builder: (_) => HelpedSheet(teaching: t, initialFormat: format, seriesId: seriesId, seriesTitle: seriesTitle),
    );

/// « Témoigner » : connexion demandée à l'invité (flux existant), puis la feuille, au format choisi.
Future<void> openTestimony(BuildContext context, WidgetRef ref, Teaching t, {TestimonyFormat format = TestimonyFormat.text}) async {
  Haptics.light();
  if (!await requireLogin(context, ref, reason: context.l10n.testifyOfferLogin)) return;
  if (!context.mounted) return;
  await showHelpedSheet(context, t, format: format);
}

/// « Témoigner » sur une série ou un podcast : débloqué dès qu'un épisode est écouté à 80 %.
Future<void> openSeriesTestimony(BuildContext context, WidgetRef ref, {required String seriesId, String? title, TestimonyFormat format = TestimonyFormat.text}) async {
  Haptics.light();
  if (!await requireLogin(context, ref, reason: context.l10n.testifyOfferLogin)) return;
  if (!context.mounted) return;
  await showHelpedSheet(context, null, format: format, seriesId: seriesId, seriesTitle: title);
}

/// Contenu de la feuille (utilisable seul dans les tests). Un message ([teaching]) ou une série ([seriesId]).
class HelpedSheet extends ConsumerStatefulWidget {
  const HelpedSheet({super.key, this.teaching, this.seriesId, this.seriesTitle, this.initialFormat = TestimonyFormat.text})
      : assert(teaching != null || seriesId != null);
  final Teaching? teaching;
  final String? seriesId;
  final String? seriesTitle;
  final TestimonyFormat initialFormat;

  @override
  ConsumerState<HelpedSheet> createState() => _HelpedSheetState();
}

class _HelpedSheetState extends ConsumerState<HelpedSheet> {
  final _text = TextEditingController();
  List<ImpactReason> _reasons = [];
  bool _anonymous = false;
  bool _sending = false;
  String? _notice;
  ImpactResult? _done;
  ImpactDraft? _sent;
  late final ImpactSummary _initial;

  late TestimonyFormat _format;
  RecordedMedia? _recorded;
  bool _consent = false;
  bool _attended = false;
  bool _touched = false;

  /// Droit de témoigner : null tant que la vérification n'a pas répondu (ou si l'API est injoignable : elle tranchera à l'envoi).
  TestimonyEligibility? _elig;
  bool _checking = false;

  /// Avancement de l'envoi du fichier (0 à 1) ; null hors envoi.
  double? _progress;

  /// Fichier déjà reçu par le serveur : un nouvel essai n'envoie plus que le témoignage.
  UploadedMedia? _uploaded;
  bool _retryable = false;

  late final TestimonyTarget _target = widget.teaching != null
      ? TestimonyTarget.teaching(widget.teaching!)
      : TestimonyTarget.series(seriesId: widget.seriesId!, seriesTitle: widget.seriesTitle);
  MyTestimony? get _existing => _initial.mine?.testimony;
  MyTestimony? get _existingMedia => _existing != null && _existing!.format.isMedia ? _existing : null;

  @override
  void initState() {
    super.initState();
    final t = widget.teaching;
    _initial = t == null
        ? const ImpactSummary(helpedCount: 0)
        : ref.read(impactOverridesProvider)[t.id] ?? ref.read(impactSummaryProvider(t.id)).value ?? ImpactSummary(helpedCount: t.helpedCount ?? 0);
    final mine = _initial.mine;
    _format = widget.initialFormat;
    if (mine != null) {
      _reasons = [...mine.reasons];
      _anonymous = mine.testimony?.anonymous ?? false;
      final ex = mine.testimony;
      if (ex != null) {
        _format = ex.format;
        _text.text = ex.format.isMedia ? '' : ex.text;
      }
    }
    _text.addListener(() => setState(() {}));
    if (_existing == null) unawaited(_checkEligibility());
  }

  Future<void> _checkEligibility() async {
    setState(() => _checking = true);
    try {
      // L'écoute part d'abord : le serveur doit la connaître avant de juger
      await ref.read(playbackSyncProvider).flush();
      final repo = ref.read(impactRepositoryProvider);
      final e = _target.isSeries ? await repo.seriesEligibility(_target.id) : await repo.eligibility(_target.id);
      if (mounted) setState(() => _elig = e);
    } catch (_) {
      // Injoignable : l'API tranchera à l'envoi
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Pas encore le droit : moins de 80 % écoutés, ni « présent au culte », ni témoignage existant.
  bool get _locked => _existing == null && _elig != null && !_elig!.eligible && !_attended;

  bool get _isMedia => _format.isMedia;
  bool get _keepMedia => _existingMedia != null && _format == _existingMedia!.format && _recorded == null;

  ImpactDraft get _textDraft => ImpactDraft(
        reasons: _reasons,
        testimony: _text.text,
        anonymous: _anonymous,
        format: _existingMedia != null ? TestimonyFormat.text : null,
        attendedService: _attended,
      );

  /// Phrase d'aide si le formulaire n'est pas prêt, sinon null.
  String? get _problem {
    final l10n = context.l10n;
    if (_reasons.length < impactMinReasons) return ImpactDraft(reasons: _reasons).problem;
    if (_locked) return null;
    if (_isMedia) {
      if (_keepMedia) return null;
      if (_recorded == null) return l10n.testifyProblemNoMedia;
      if (_recorded!.tooLarge) return l10n.testifyTooLarge;
      if (!_consent) return l10n.testifyProblemConsent;
      return null;
    }
    return _textDraft.problem;
  }

  void _chooseFormat(TestimonyFormat f) {
    if (f == _format) return;
    // Voix ou visage : changer de format efface l'enregistrement et le consentement
    unawaited(deleteRecording(_recorded?.path));
    setState(() {
      _recorded = null;
      _consent = false;
      _uploaded = null;
      _notice = null;
      _format = f;
    });
  }

  void _recordedChanged(RecordedMedia? m) => setState(() {
        _recorded = m;
        _uploaded = null;
        _consent = m == null ? false : _consent;
      });

  Future<void> _send() async {
    setState(() => _touched = true);
    if (_problem != null || _sending) return;
    // Série : rien à envoyer tant que le droit n'est pas acquis (pas de « m'a aidé » sur une série)
    if (_locked && _target.isSeries) return;
    setState(() {
      _sending = true;
      _notice = null;
      _retryable = false;
    });
    final repo = ref.read(impactRepositoryProvider);
    try {
      final ImpactDraft draft;
      if (_locked) {
        // Pas encore le droit de témoigner : seule la réaction « m'a aidé » part
        draft = ImpactDraft(reasons: _reasons, reactionOnly: true);
      } else if (_isMedia && _recorded != null) {
        var up = _uploaded;
        if (up == null) {
          setState(() => _progress = 0);
          up = await repo.uploadMedia(_format, _recorded!.path, contentType: _recorded!.mime, onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          });
          _uploaded = up;
        }
        draft = ImpactDraft(
          reasons: _reasons,
          format: _format,
          mediaId: up.id,
          media: TestimonyMedia(id: up.id, format: _format, status: up.status, durationSec: _recorded!.durationSec),
          consentMedia: _consent,
          attendedService: _attended,
          episodeId: _elig?.episode?.id,
        );
      } else if (_isMedia) {
        draft = ImpactDraft(reasons: _reasons, format: _format, keepMedia: true, media: _existingMedia?.media, attendedService: _attended);
      } else {
        draft = ImpactDraft(
          reasons: _reasons,
          testimony: _text.text,
          anonymous: _anonymous,
          format: _existingMedia != null ? TestimonyFormat.text : null,
          attendedService: _attended,
          episodeId: _elig?.episode?.id,
        );
      }
      final r = _target.isSeries ? await repo.submitSeries(_target.id, draft) : await repo.submit(_target.id, draft);
      final t = widget.teaching;
      if (t != null) {
        final base = ref.read(impactOverridesProvider)[t.id] ?? _initial;
        ref.read(impactOverridesProvider.notifier).set(t.id, base.saved(r, draft));
      }
      Haptics.light();
      unawaited(deleteRecording(_recorded?.path));
      if (mounted) {
        setState(() {
          _done = r;
          _sent = draft;
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 401) {
        // Session expirée : on repasse par la connexion
        Navigator.of(context).pop();
        showToast(context, ImpactMessages.login, kind: BannerKind.notice);
        return;
      }
      _fail(e);
    } catch (e) {
      if (mounted) _fail(e);
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _progress = null;
        });
      }
    }
  }

  void _fail(Object e) {
    final uploading = _isMedia && _uploaded == null && _recorded != null;
    final status = e is ApiException ? e.status : null;
    // Réseau faible, coupure, serveur occupé : le fichier est gardé, on peut réessayer sans refaire
    final network = e is! ApiException || status == null || status == 0 || status >= 500;
    if (uploading && network) {
      setState(() {
        _retryable = true;
        _notice = context.l10n.testifyUploadFailed;
      });
      return;
    }
    // 403 sans être de l'équipe : le seuil de 80 % (l'API l'explique dans la langue de la requête)
    final threshold = e is ApiException && status == 403 && _elig != null && !_elig!.eligible && !_elig!.isStaff && e.message.trim().isNotEmpty;
    setState(() {
      _retryable = _isMedia && _recorded != null && network;
      _notice = threshold ? e.toString() : impactErrorText(e);
    });
  }

  Future<void> _remove() async {
    final ok = await confirmRemoveHelped(context);
    if (!ok || !mounted) return;
    final navigator = Navigator.of(context);
    final removed = await removeHelped(context, ref, widget.teaching!);
    if (removed && navigator.mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: c.opaqueSeparator, borderRadius: BorderRadius.circular(AppRadius.pill)),
              ),
            ),
            const SizedBox(height: 14),
            if (_done != null) _thanks(context, _done!) else ..._form(context),
          ]),
        ),
      ),
    );
  }

  Widget _closeButton(BuildContext context) => RoundIconButton(
        icon: CupertinoIcons.xmark,
        label: context.l10n.commonClose,
        size: 32,
        iconSize: 16,
        background: context.colors.fill,
        onPressed: () => Navigator.of(context).pop(),
      );

  /// Verrou : « Encore X % à écouter », barre d'avancement, et discrètement « J'étais présent(e) au culte ».
  Widget _lockedBlock(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final e = _elig!;
    Widget box(List<Widget> children) => Container(
          key: const ValueKey('testimony-locked'),
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.all(14),
          decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.md)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        );
    if (e.isStaff) return box([Text(l10n.testifyLockedStaff, style: AppText.footnote.tint(c.label).copyWith(height: 1.4))]);
    if (_attended) {
      return box([
        Text(l10n.testifyAttendedNote, key: const ValueKey('attended-note'), style: AppText.footnote.tint(c.label).copyWith(height: 1.4)),
        CupertinoButton(
          key: const ValueKey('attended-undo'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 36),
          onPressed: () => setState(() => _attended = false),
          child: Text(l10n.testifyAttendedUndo, style: AppText.footnoteEmphasized.tint(c.accentText)),
        ),
      ]);
    }
    return box([
      Text(l10n.testifyLockedTitle(e.remainingPercent), key: const ValueKey('locked-title'), style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Semantics(
        label: l10n.testifyAttendedMeter(e.listenedPercent),
        value: '${e.listenedPercent}',
        child: ThinProgress(key: const ValueKey('locked-meter'), value: e.listenedPercent / 100, height: 6),
      ),
      const SizedBox(height: 8),
      Text(_target.isSeries ? l10n.testifySeriesLocked : l10n.testifyLockedBody(e.listenedPercent),
          style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
      if (e.canClaimAttendance)
        CupertinoButton(
          key: const ValueKey('attended-link'),
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 40),
          onPressed: () => setState(() => _attended = true),
          child: Text(l10n.testifyAttendedLink, style: AppText.footnote.tint(c.secondaryLabel).copyWith(decoration: TextDecoration.underline)),
        ),
    ]);
  }

  List<Widget> _writePanel(BuildContext context) {
    final c = context.colors;
    final n = _text.text.trim().length;
    return [
      Text(context.l10n.impactTestimonyPrompt, style: AppText.subheadlineEmphasized),
      const SizedBox(height: 8),
      CupertinoTextField(
        key: const ValueKey('testimony-field'),
        controller: _text,
        placeholder: context.l10n.impactTestimonyPlaceholder,
        minLines: 3,
        maxLines: 6,
        textCapitalization: TextCapitalization.sentences,
        inputFormatters: [LengthLimitingTextInputFormatter(testimonyMaxLength)],
        padding: const EdgeInsets.all(12),
        style: AppText.body.tint(c.label),
        placeholderStyle: AppText.body.tint(c.tertiaryLabel),
        decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: c.separator)),
      ),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(
          child: Text(
            n > 0 && n < testimonyMinLength
                ? context.l10n.impactTestimonyMinHint(testimonyMinLength)
                : context.l10n.impactTestimonyRangeHint(testimonyMinLength, testimonyMaxLength),
            style: AppText.caption1.tint(c.secondaryLabel),
          ),
        ),
        Text('$n / $testimonyMaxLength',
            key: const ValueKey('testimony-counter'),
            semanticsLabel: context.l10n.impactTestimonyCounterSemantics(n, testimonyMaxLength),
            style: AppText.caption1.tint(c.secondaryLabel).tabular),
      ]),
      const SizedBox(height: 10),
      MergeSemantics(
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.l10n.impactAnonymous, style: AppText.body),
              Text(context.l10n.impactAnonymousHint, style: AppText.footnote.tint(c.secondaryLabel)),
            ]),
          ),
          CupertinoSwitch(
            key: const ValueKey('anonymous-switch'),
            value: _anonymous,
            activeTrackColor: c.accent,
            onChanged: (v) => setState(() => _anonymous = v),
          ),
        ]),
      ),
    ];
  }

  /// Voix ou vidéo : enregistrement, consentement obligatoire, pas d'anonymat (la raison est donnée).
  List<Widget> _mediaPanel(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final voice = _format == TestimonyFormat.voice;
    return [
      if (_keepMedia && _existingMedia != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(voice ? l10n.testifyKeptVoice : l10n.testifyKeptVideo, style: AppText.footnote.tint(c.secondaryLabel)),
        ),
      if (voice)
        VoiceRecorderPanel(key: const ValueKey('voice-recorder'), value: _recorded, onChanged: _recordedChanged, onNotice: (m) => setState(() => _notice = m))
      else
        VideoRecorderPanel(key: const ValueKey('video-recorder'), value: _recorded, onChanged: _recordedChanged, onNotice: (m) => setState(() => _notice = m)),
      const SizedBox(height: 12),
      MergeSemantics(
        child: GestureDetector(
          key: const ValueKey('consent-row'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _consent = !_consent),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 10),
              child: Semantics(
                checked: _consent,
                child: Icon(_consent ? CupertinoIcons.checkmark_square_fill : CupertinoIcons.square,
                    key: const ValueKey('consent-box'), size: 24, color: _consent ? c.accent : c.secondaryLabel),
              ),
            ),
            Expanded(child: Text(voice ? l10n.testifyConsentVoice : l10n.testifyConsentVideo, style: AppText.subheadline.copyWith(height: 1.35))),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(CupertinoIcons.person_crop_circle_badge_xmark, size: 18, color: c.secondaryLabel),
        const SizedBox(width: 8),
        Expanded(child: Text(l10n.testifyNoAnonymous, key: const ValueKey('no-anonymous'), style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.35))),
      ]),
    ];
  }

  List<Widget> _form(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final full = _reasons.length >= impactMaxReasons;
    final problem = _problem;
    final showFormats = !_checking && !_locked;
    final series = _target.isSeries;
    final episode = _elig?.episode;
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(l10n.impactSheetTitle, style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(width: 8),
        _closeButton(context),
      ]),
      const SizedBox(height: 4),
      Text(full ? l10n.impactReasonsMax : l10n.impactReasonsChoose, style: AppText.footnote.tint(c.secondaryLabel)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final r in ImpactReason.values)
          ReasonPill(
            key: ValueKey('reason-${r.api}'),
            label: r.label,
            selected: _reasons.contains(r),
            enabled: _reasons.contains(r) || !full,
            onTap: () => setState(() => _reasons = toggleReason(_reasons, r)),
          ),
      ]),
      if (_checking)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text(l10n.testifyChecking, key: const ValueKey('testify-checking'), style: AppText.footnote.tint(c.secondaryLabel)),
        ),
      if (_elig != null && (_locked || _attended) && !_elig!.eligible) _lockedBlock(context),
      if (showFormats) ...[
        const SizedBox(height: AppSpace.md),
        if (series && episode != null) ...[
          Text(l10n.testifySeriesMention(episode.title), key: const ValueKey('series-mention'), style: AppText.footnote.tint(c.secondaryLabel)),
          const SizedBox(height: 10),
        ],
        Semantics(
          label: l10n.testifyFormatGroup,
          container: true,
          child: Segmented<TestimonyFormat>(
            key: const ValueKey('format-tabs'),
            value: _format,
            segments: {
              TestimonyFormat.text: l10n.testifyFormatText,
              TestimonyFormat.voice: l10n.testifyFormatVoice,
              TestimonyFormat.video: l10n.testifyFormatVideo,
            },
            onChanged: _chooseFormat,
          ),
        ),
        const SizedBox(height: 14),
        ...(_isMedia ? _mediaPanel(context) : _writePanel(context)),
      ],
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(color: c.fill, shape: AppRadius.shape(AppRadius.md)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(testimonyCharterReminder, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
          CupertinoButton(
            key: const ValueKey('charter-link'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(0, 36),
            onPressed: () => showCharterSheet(context),
            child: Text(l10n.impactReadCharter, style: AppText.footnoteEmphasized.tint(c.accentText)),
          ),
        ]),
      ),
      if (_notice != null) ...[
        const SizedBox(height: 12),
        GentleNotice(text: _notice!),
      ],
      if (_progress != null) ...[
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          label: l10n.testifyUploading((_progress! * 100).round()),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ThinProgress(key: const ValueKey('upload-progress'), value: _progress!, height: 6),
            const SizedBox(height: 4),
            Text(l10n.testifyUploading((_progress! * 100).round()), style: AppText.caption1.tint(c.secondaryLabel).tabular),
          ]),
        ),
      ],
      if (problem != null && (_reasons.isNotEmpty ? (_touched || !_isMedia) : false)) ...[
        const SizedBox(height: 10),
        Text(problem, key: const ValueKey('testify-problem'), style: AppText.footnote.tint(c.secondaryLabel)),
      ],
      const SizedBox(height: 16),
      PrimaryButton(
        key: const ValueKey('helped-send'),
        label: _retryable ? l10n.testifyRetry : l10n.impactSend,
        loading: _sending,
        // Média : le bouton reste actif pour expliquer ce qui manque ; la raison reste le seul prérequis dur
        onPressed: (_reasons.isEmpty || (_locked && _target.isSeries) || (!_isMedia && problem != null)) ? null : _send,
      ),
      if (_initial.helped && widget.teaching != null)
        Center(
          child: CupertinoButton(
            key: const ValueKey('helped-remove'),
            onPressed: _sending ? null : _remove,
            child: Text(l10n.impactRemoveMine, style: AppText.subheadlineEmphasized.tint(c.secondaryLabel)),
          ),
        ),
    ];
  }

  Widget _thanks(BuildContext context, ImpactResult r) {
    final c = context.colors;
    final t = widget.teaching;
    final mine = t == null ? null : ref.watch(impactOverridesProvider)[t.id]?.mine?.testimony;
    final media = (_sent?.isMedia ?? false) && r.testimony != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(alignment: Alignment.topRight, child: _closeButton(context)),
      Center(
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
          child: Icon(helpedIcon, size: 30, color: c.accentText),
        ),
      ),
      const SizedBox(height: 14),
      Semantics(
        liveRegion: true,
        child: Text(media ? context.l10n.testifyThanksMedia : impactThanks(r),
            key: const ValueKey('helped-thanks'), textAlign: TextAlign.center, style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
      ),
      if (t != null) ...[
        const SizedBox(height: 8),
        Text(
          helpedTitle(ref.watch(impactOverridesProvider)[t.id]?.helpedCount ?? r.helpedCount),
          textAlign: TextAlign.center,
          style: AppText.subheadline.tint(c.secondaryLabel),
        ),
      ],
      if (mine != null) ...[
        const SizedBox(height: 14),
        TestimonyStatusChip(testimony: mine),
      ],
      const SizedBox(height: 20),
      PrimaryButton(label: context.l10n.commonClose, onPressed: () => Navigator.of(context).pop()),
    ]);
  }
}

/// Confirmation avant de retirer son « m'a aidé » (et son témoignage).
Future<bool> confirmRemoveHelped(BuildContext context) async {
  final ok = await showCupertinoModalPopup<bool>(
    context: context,
    useRootNavigator: true,
    builder: (s) => CupertinoActionSheet(
      title: Text(context.l10n.impactRemoveConfirmTitle),
      message: Text(context.l10n.impactRemoveConfirmMessage),
      actions: [CupertinoActionSheetAction(onPressed: () => Navigator.pop(s, true), child: Text(context.l10n.impactRemove))],
      cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(s, false), child: Text(context.l10n.commonCancel)),
    ),
  );
  return ok == true;
}

/// Retire le « m'a aidé » ; renvoie true si c'est fait.
Future<bool> removeHelped(BuildContext context, WidgetRef ref, Teaching t) async {
  try {
    final count = await ref.read(impactRepositoryProvider).remove(t.id);
    final base = ref.read(impactOverridesProvider)[t.id] ?? ref.read(impactSummaryProvider(t.id)).value ?? ImpactSummary(helpedCount: count);
    ref.read(impactOverridesProvider.notifier).set(t.id, base.removed(count));
    if (context.mounted) showToast(context, ImpactMessages.removed, kind: BannerKind.success);
    return true;
  } catch (e) {
    if (context.mounted) showToast(context, impactErrorText(e), kind: BannerKind.notice);
    return false;
  }
}

/// Charte des témoignages (texte de l'API, sinon texte de repli).
Future<void> showCharterSheet(BuildContext context) => showAppSheet<void>(
      context,
      Consumer(builder: (sheet, ref, _) {
        final c = sheet.colors;
        final text = ref.watch(testimonyCharterProvider).value ?? testimonyCharterFallback;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.7),
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Semantics(header: true, child: Text(context.l10n.testimonyCharterTitle, style: AppText.title3.copyWith(fontWeight: FontWeight.w700)))),
                RoundIconButton(
                  icon: CupertinoIcons.xmark,
                  label: context.l10n.commonClose,
                  size: 32,
                  iconSize: 16,
                  background: c.fill,
                  onPressed: () => Navigator.of(sheet).pop(),
                ),
              ]),
              const SizedBox(height: 12),
              Text(text, key: const ValueKey('charter-text'), style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.5)),
            ]),
          ),
        );
      }),
    );

/// Pastille de raison sélectionnable.
class ReasonPill extends StatelessWidget {
  const ReasonPill({super.key, required this.label, required this.selected, required this.onTap, this.enabled = true});
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.accentText : c.label;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, 40),
          onPressed: enabled
              ? () {
                  Haptics.selection();
                  onTap();
                }
              : null,
          child: AnimatedContainer(
            duration: AppMotion.fade(context, AppMotion.fast),
            constraints: const BoxConstraints(minHeight: 38),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: ShapeDecoration(
              color: selected ? c.accentSoft : c.background,
              shape: StadiumBorder(side: BorderSide(color: selected ? c.accentText : c.separator, width: selected ? 1.5 : 1)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (selected) ...[Icon(CupertinoIcons.checkmark, size: 14, color: fg), const SizedBox(width: 6)],
              Flexible(child: Text(label, style: AppText.subheadline.copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.w500, color: fg))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Message doux (fond neutre, icône d'information) : jamais de rouge.
class GentleNotice extends StatelessWidget {
  const GentleNotice({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('impact-notice'),
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.md)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(CupertinoIcons.info_circle, size: 18, color: c.accentText),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppText.footnote.tint(c.label).copyWith(height: 1.4))),
        ]),
      ),
    );
  }
}

/// Statut de mon témoignage : En relecture / Publié / Non retenu (avec motif).
class TestimonyStatusChip extends StatelessWidget {
  const TestimonyStatusChip({super.key, required this.testimony});
  final MyTestimony testimony;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = testimonyStatusText(testimony);
    final icon = switch (testimony.status) {
      TestimonyStatus.approved => CupertinoIcons.checkmark_seal_fill,
      TestimonyStatus.rejected => CupertinoIcons.pencil_circle,
      TestimonyStatus.pending => CupertinoIcons.clock,
    };
    return MergeSemantics(
      child: Container(
        key: const ValueKey('testimony-status'),
        padding: const EdgeInsets.all(12),
        decoration: ShapeDecoration(color: c.fill, shape: AppRadius.shape(AppRadius.md)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: c.accentText),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.title, style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(s.detail, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ── Section des témoignages (sous la prédication) ─────────────────────────

/// Feuille des témoignages d'un message (« Ce message a aidé N personnes »).
Future<void> showTestimoniesSheet(BuildContext context, Teaching t) {
  Haptics.light();
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: AppColors.barrier,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 1,
      snap: true,
      snapSizes: const [0.72],
      builder: (context, scroll) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.secondaryBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
        child: ImpactSection(teaching: t, scrollController: scroll),
      ),
    ),
  );
}

/// Résumé, mon témoignage et témoignages publiés (pagination « Voir plus »).
class ImpactSection extends ConsumerStatefulWidget {
  const ImpactSection({super.key, required this.teaching, this.scrollController, this.now});
  final Teaching teaching;
  final ScrollController? scrollController;

  /// Heure de référence des dates relatives (tests).
  final DateTime? now;

  @override
  ConsumerState<ImpactSection> createState() => _ImpactSectionState();
}

class _ImpactSectionState extends ConsumerState<ImpactSection> {
  final _items = <TestimonyPublic>[];
  String? _cursor;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await ref.read(impactRepositoryProvider).testimonies(widget.teaching.id, cursor: more ? _cursor : null);
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        final seen = _items.map((t) => t.id).toSet();
        _items.addAll(page.items.where((t) => !seen.contains(t.id)));
        _cursor = page.nextCursor;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _report(TestimonyPublic t) async {
    final action = await showCupertinoModalPopup<String>(
      context: context,
      useRootNavigator: true,
      builder: (s) => CupertinoActionSheet(
        actions: [CupertinoActionSheetAction(onPressed: () => Navigator.pop(s, 'report'), child: Text(context.l10n.testimonyReport))],
        cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(s), child: Text(context.l10n.commonCancel)),
      ),
    );
    if (action != 'report' || !mounted) return;
    if (!await requireLogin(context, ref, reason: context.l10n.testimonyReportLoginReason) || !mounted) return;
    // Motif en texte libre (l'API le transmet tel quel à l'équipe de l'église)
    final l10n = context.l10n;
    final reasons = [
      for (final label in [
        l10n.testimonyReportReasonPrivacy,
        l10n.testimonyReportReasonHurtful,
        l10n.testimonyReportReasonSpam,
        l10n.testimonyReportReasonOther,
      ])
        (label, label),
    ];
    final reason = await showCupertinoModalPopup<String>(
      context: context,
      useRootNavigator: true,
      builder: (s) => CupertinoActionSheet(
        title: Text(l10n.testimonyReportTitle),
        message: Text(l10n.testimonyReportMessage),
        actions: [for (final (code, label) in reasons) CupertinoActionSheetAction(onPressed: () => Navigator.pop(s, code), child: Text(label))],
        cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(s), child: Text(context.l10n.commonCancel)),
      ),
    );
    if (reason == null || !mounted) return;
    try {
      await ref.read(impactRepositoryProvider).report(t.id, reason: reason);
      if (mounted) showToast(context, ImpactMessages.reported, kind: BannerKind.success);
    } catch (e) {
      if (mounted) showToast(context, impactErrorText(e), kind: BannerKind.notice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = widget.teaching;
    final s = watchImpact(ref, t);
    final mine = s.mine;
    final breakdown = reasonBreakdown(s.reasons);
    return ListView(
      controller: widget.scrollController,
      padding: EdgeInsets.fromLTRB(16, 10, 16, MediaQuery.paddingOf(context).bottom + 24),
      children: [
        Center(
          child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.opaqueSeparator, borderRadius: BorderRadius.circular(AppRadius.pill))),
        ),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text(
            s.helpedCount > 0 ? helpedTitle(s.helpedCount) : context.l10n.impactDidItHelpYou,
            key: const ValueKey('impact-title'),
            style: AppText.title3.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if (breakdown.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final b in breakdown) _CountPill(text: b.text)]),
        ],
        const SizedBox(height: 14),
        if (mine == null)
          PrimaryButton(label: context.l10n.impactHelpedMe, icon: helpedIcon, height: 48, onPressed: () => openHelped(context, ref, t))
        else
          _MyImpactCard(teaching: t, mine: mine),
        const SizedBox(height: AppSpace.xl),
        if (_items.isNotEmpty) ...[
          Text(context.l10n.testimoniesTitle, style: AppText.headline.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final item in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TestimonyQuoteCard(testimony: item, now: widget.now, onMore: () => _report(item)),
            ),
        ] else if (!_loading && !_failed)
          Text(context.l10n.testimoniesEmpty,
              style: AppText.subheadline.tint(c.secondaryLabel)),
        if (_failed)
          GentleNotice(text: context.l10n.testimoniesLoadFailed),
        if (_loading)
          const Padding(padding: EdgeInsets.all(12), child: Center(child: AppSpinner()))
        else if (_cursor != null || _failed)
          Center(
            child: CupertinoButton(
              key: const ValueKey('testimonies-more'),
              onPressed: () => _load(more: !_failed || _items.isNotEmpty),
              child: Text(_failed ? context.l10n.commonRetry : context.l10n.testimoniesSeeMore, style: AppText.subheadlineEmphasized.tint(c.accentText)),
            ),
          ),
      ],
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: ShapeDecoration(color: c.accentSoft, shape: const StadiumBorder()),
      child: Text(text, style: AppText.footnoteEmphasized.tint(c.accentText).tabular),
    );
  }
}

/// Mon « m'a aidé » : raisons, témoignage et son statut ; Modifier ou Retirer.
class _MyImpactCard extends ConsumerWidget {
  const _MyImpactCard({required this.teaching, required this.mine});
  final Teaching teaching;
  final MyImpact mine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final testimony = mine.testimony;
    return Container(
      key: const ValueKey('my-impact'),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.background, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(helpedIcon, size: 18, color: c.accentText),
          const SizedBox(width: 8),
          Expanded(child: Text(context.l10n.impactItHelpedYou, style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w700))),
        ]),
        if (mine.reasons.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(reasonsShort(mine.reasons), style: AppText.footnote.tint(c.secondaryLabel)),
        ],
        if (testimony != null) ...[
          const SizedBox(height: 10),
          if (testimony.format.isMedia)
            Row(children: [
              Icon(formatIcon(testimony.format), size: 18, color: c.accentText),
              const SizedBox(width: 8),
              Text(
                testimony.format == TestimonyFormat.voice ? context.l10n.testifyFormatVoice : context.l10n.testifyFormatVideo,
                style: AppText.subheadlineEmphasized.tint(c.label),
              ),
              if (testimony.media?.durationSec != null) Text(' · ${clockOf(testimony.media!.durationSec!)}', style: AppText.subheadline.tint(c.secondaryLabel).tabular),
            ])
          else
            Text(context.l10n.testimonyQuote(testimony.text), maxLines: 4, overflow: TextOverflow.ellipsis, style: AppText.subheadline.copyWith(fontStyle: FontStyle.italic, height: 1.4)),
          const SizedBox(height: 10),
          TestimonyStatusChip(testimony: testimony),
        ],
        const SizedBox(height: 6),
        Wrap(spacing: 4, children: [
          CupertinoButton(
            key: const ValueKey('my-impact-edit'),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: const Size(44, 44),
            onPressed: () => showHelpedSheet(context, teaching),
            child: Text(testimony == null ? context.l10n.impactAddTestimony : context.l10n.impactEdit, style: AppText.subheadlineEmphasized.tint(c.accentText)),
          ),
          CupertinoButton(
            key: const ValueKey('my-impact-remove'),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: const Size(44, 44),
            onPressed: () async {
              if (await confirmRemoveHelped(context) && context.mounted) await removeHelped(context, ref, teaching);
            },
            child: Text(context.l10n.impactRemove, style: AppText.subheadlineEmphasized.tint(c.secondaryLabel)),
          ),
        ]),
      ]),
    );
  }
}

/// Carte d'un témoignage publié (sous la prédication) : citation pour l'écrit, petit lecteur intégré
/// pour une note vocale, carte verticale qui s'ouvre en plein écran pour une vidéo.
class TestimonyQuoteCard extends StatelessWidget {
  const TestimonyQuoteCard({super.key, required this.testimony, this.onMore, this.now});
  final TestimonyPublic testimony;
  final VoidCallback? onMore;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = testimony;
    final when = formatAgo(t.createdAt, now: now);
    final byline = [t.displayName, when].where((s) => s.isNotEmpty).join(' · ');
    final more = onMore == null
        ? null
        : CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: onMore,
            child: Icon(CupertinoIcons.ellipsis, size: 20, color: c.secondaryLabel, semanticLabel: context.l10n.testimonyMoreOptions),
          );
    final hasCaption = t.text.trim().isNotEmpty;
    final series = t.series;

    if (t.format.isMedia && t.hasMedia) {
      final video = t.format == TestimonyFormat.video;
      final info = <Widget>[
        if (hasCaption) Text(t.text, style: AppText.subheadline.copyWith(height: 1.4)),
        if (t.reasons.isNotEmpty) ...[
          SizedBox(height: hasCaption ? 8 : 0),
          Text(reasonsShort(t.reasons), style: AppText.footnoteEmphasized.tint(c.accentText)),
        ],
        const SizedBox(height: 4),
        Text(byline, style: AppText.footnote.tint(c.secondaryLabel)),
        if (series != null && series.title.isNotEmpty)
          Text(context.l10n.testimonyFromSeries(series.title), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
      ];
      return Container(
        key: ValueKey('testimony-${t.id}'),
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        decoration: ShapeDecoration(color: c.background, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: video
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    VideoTestimonyCard(testimony: t, width: 112, showName: false),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: info)),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    VoiceNotePlayer(testimony: t),
                    const SizedBox(height: 10),
                    ...info,
                  ]),
          ),
          ?more,
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      decoration: ShapeDecoration(color: c.background, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Semantics(
            label: when.isEmpty
                ? context.l10n.testimonySemantics(t.displayName, t.text)
                : context.l10n.testimonySemanticsWhen(t.displayName, when, t.text),
            excludeSemantics: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(CupertinoIcons.quote_bubble, size: 18, color: c.accentText),
              const SizedBox(height: 6),
              Text(t.text, style: AppText.body.copyWith(height: 1.45)),
              if (t.reasons.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(reasonsShort(t.reasons), style: AppText.footnoteEmphasized.tint(c.accentText)),
              ],
              const SizedBox(height: 4),
              Text(byline, style: AppText.footnote.tint(c.secondaryLabel)),
              if (series != null && series.title.isNotEmpty)
                Text(context.l10n.testimonyFromSeries(series.title), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
            ]),
          ),
        ),
        ?more,
      ]),
    );
  }
}

/// Ligne « Ce message a aidé N personnes » sous la vidéo (ouvre les témoignages) ;
/// rien tant que personne n'a dit avoir été aidé.
class ImpactPreviewRow extends ConsumerWidget {
  const ImpactPreviewRow({super.key, required this.teaching});
  final Teaching teaching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = watchImpact(ref, teaching);
    if (s.helpedCount <= 0 && !s.helped) return const SizedBox.shrink();
    final parts = reasonBreakdown(s.reasons).take(3).map((b) => b.text).join(' · ');
    return Semantics(
      button: true,
      label: '${helpedTitle(s.helpedCount)}${parts.isEmpty ? '' : ', $parts'}. ${context.l10n.impactSeeTestimonies}',
      excludeSemantics: true,
      child: Pressable(
        scale: 0.98,
        onTap: () => showTestimoniesSheet(context, teaching),
        child: Container(
          key: const ValueKey('impact-preview'),
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 9),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md, side: BorderSide(color: c.separator))),
          child: Row(children: [
            Icon(helpedIcon, size: 18, color: c.accentText),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(helpedTitle(s.helpedCount), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.copyWith(fontWeight: FontWeight.w700)),
                if (parts.isNotEmpty)
                  Text(parts, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
              ]),
            ),
            const SizedBox(width: 6),
            Icon(CupertinoIcons.chevron_up_chevron_down, size: 14, color: c.tertiaryLabel),
          ]),
        ),
      ),
    );
  }
}

// ── Accueil ─────────────────────────

/// Icône d'un besoin (nom simple fourni par l'API), repli générique.
IconData needIcon(String? key) => switch ((key ?? '').trim().toLowerCase()) {
      'heart' || 'grief' => CupertinoIcons.heart,
      'cloud' || 'anxiety' => CupertinoIcons.cloud,
      'family' => CupertinoIcons.person_2,
      'finance' => CupertinoIcons.money_dollar_circle,
      'healing' => CupertinoIcons.bandage,
      'doubt' => CupertinoIcons.question_circle,
      'forgiveness' => CupertinoIcons.hand_raised,
      'new-believer' => CupertinoIcons.leaf_arrow_circlepath,
      'youth' => CupertinoIcons.sparkles,
      'users' => CupertinoIcons.person_2,
      'wallet' => CupertinoIcons.money_dollar_circle,
      'pill' => CupertinoIcons.bandage,
      'help' => CupertinoIcons.question_circle,
      'hand' => CupertinoIcons.hand_raised,
      'sprout' => CupertinoIcons.leaf_arrow_circlepath,
      'sparkles' => CupertinoIcons.sparkles,
      'sun' => CupertinoIcons.sun_max,
      'book' => CupertinoIcons.book,
      'home' => CupertinoIcons.house,
      _ => CupertinoIcons.circle_grid_hex,
    };

/// Carte « Ce message a touché des vies » : citation en grand, raisons, prénom, puis la
/// prédication (pochette, titre, bouton lecture). Toucher : ouvre la prédication.
class FeaturedTestimonyCard extends ConsumerWidget {
  const FeaturedTestimonyCard({super.key, required this.testimony, this.width = 292});
  final TestimonyPublic testimony;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = testimony;
    final teaching = t.teaching;
    void open() {
      if (teaching != null) playAndOpen(context, ref, teaching);
    }

    // Vidéo : carte verticale, plein écran au toucher (le titre du message est rappelé dessus)
    if (t.format == TestimonyFormat.video && t.hasMedia) {
      return VideoTestimonyCard(testimony: t, width: 150, subtitle: teaching?.title);
    }
    final voice = t.format == TestimonyFormat.voice && t.hasMedia;

    return Semantics(
      button: teaching != null,
      label: '${context.l10n.testimonySemantics(t.displayName, t.text)}${t.reasons.isEmpty ? '' : '. ${reasonsShort(t.reasons)}'}'
          '${teaching == null ? '' : '. ${context.l10n.testimonyMessageSemantics(teaching.title, teaching.preacher.fullName)}'}',
      excludeSemantics: !voice,
      child: Pressable(
        scale: 0.98,
        onTap: teaching == null ? null : open,
        child: Container(
          width: width,
          padding: const EdgeInsets.all(14),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator, width: 0.5))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(voice ? CupertinoIcons.mic_fill : CupertinoIcons.quote_bubble_fill, size: 20, color: c.accentText),
            const SizedBox(height: 8),
            Expanded(
              child: voice
                  // Note vocale : petit lecteur intégré, puis la légende s'il y en a une
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      VoiceNotePlayer(testimony: t),
                      if (t.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(context.l10n.testimonyQuote(t.text), maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.subheadline.copyWith(fontWeight: FontWeight.w600, height: 1.35)),
                      ],
                    ])
                  : Text(
                      context.l10n.testimonyQuote(t.text),
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.callout.copyWith(fontWeight: FontWeight.w600, height: 1.35, letterSpacing: -0.2),
                    ),
            ),
            const SizedBox(height: 8),
            if (t.reasons.isNotEmpty)
              Text(reasonsShort(t.reasons), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.tint(c.accentText)),
            Text('— ${t.displayName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
            if (teaching != null) ...[
              const SizedBox(height: 10),
              Container(height: 0.5, color: c.separator),
              const SizedBox(height: 10),
              Row(children: [
                TeachingThumb(teaching: teaching, width: 48, wide: false, badge: false),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(teaching.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w600)),
                    Text(teaching.preacher.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption1.tint(c.secondaryLabel)),
                  ]),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                  child: Icon(CupertinoIcons.play_fill, size: 16, color: c.onAccent),
                ),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}
