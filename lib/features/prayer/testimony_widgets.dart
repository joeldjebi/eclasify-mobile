import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/impact.dart' show TestimonyFormat, UploadedMedia, impactRepositoryProvider;

import '../../core/i18n/i18n.dart';
import '../../core/prayer/intercession_models.dart';
import '../../core/prayer/prayer_models.dart';
import '../../core/prayer/prayer_state.dart';
import '../../core/testimony/recording.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../impact/testify_media_panels.dart';
import '../impact/testimony_media_view.dart';
import 'intercession_widgets.dart';
import 'prayer_widgets.dart';

enum TestimonySheetMode { answer, create, edit }

/// Feuille d'exaucement (« Marquer comme exaucée » avec témoignage facultatif) ou d'écriture /
/// modification du témoignage. Renvoie true si quelque chose a été enregistré.
/// [testify] : parcours « Témoigner » (accueil, Profil) : le témoignage est obligatoire, et une
/// demande encore ouverte est marquée exaucée en même temps.
Future<bool> showTestimonySheet(BuildContext context, {required PrayerRequest request, required TestimonySheetMode mode, bool testify = false}) async =>
    await showAppSheet<bool>(context, _TestimonySheet(request: request, mode: mode, testify: testify)) ?? false;

class _TestimonySheet extends ConsumerStatefulWidget {
  const _TestimonySheet({required this.request, required this.mode, this.testify = false});
  final PrayerRequest request;
  final TestimonySheetMode mode;
  final bool testify;

  @override
  ConsumerState<_TestimonySheet> createState() => _TestimonySheetState();
}

class _TestimonySheetState extends ConsumerState<_TestimonySheet> {
  late final _text = TextEditingController(text: _existing?.format.isMedia == true ? '' : (_existing?.text ?? ''));
  late final _thanks = TextEditingController(text: widget.request.testimony?.thanksNote ?? '');
  late final _city = TextEditingController(text: widget.request.testimony?.city ?? '');
  late bool _anonymous = widget.request.testimony?.anonymous ?? widget.request.anonymous;
  // Coché par défaut : le fidèle peut décocher avant d’envoyer
  late bool _consent = widget.request.testimony?.publicConsent ?? true;
  bool _sending = false;
  String? _error;

  // Note vocale ou vidéo
  late TestimonyFormat _format = _existing?.format ?? TestimonyFormat.text;
  RecordedMedia? _recorded;
  bool _mediaConsent = false;

  /// Fichier déjà reçu par le serveur : un nouvel essai n'envoie plus que le témoignage.
  UploadedMedia? _uploaded;

  /// Avancement de l'envoi du fichier (0 à 1) ; null hors envoi.
  double? _progress;

  PrayerTestimony? get _existing => widget.request.testimony;

  /// Modification : la voix ou la vidéo déjà envoyée est gardée tant qu'on n'en enregistre pas une autre.
  bool get _keepMedia => _existing != null && _existing!.format == _format && _format.isMedia && _recorded == null;

  @override
  void dispose() {
    _text.dispose();
    _thanks.dispose();
    _city.dispose();
    unawaited(deleteRecording(_recorded?.path));
    super.dispose();
  }

  void _chooseFormat(TestimonyFormat f) {
    if (f == _format) return;
    Haptics.selection();
    // Voix ou visage : changer de format efface l'enregistrement et son consentement
    unawaited(deleteRecording(_recorded?.path));
    setState(() {
      _format = f;
      _recorded = null;
      _uploaded = null;
      _mediaConsent = false;
      _error = null;
    });
  }

  void _recordedChanged(RecordedMedia? m) => setState(() {
        _recorded = m;
        _uploaded = null;
        if (m == null) _mediaConsent = false;
        _error = null;
      });

  /// [skip] : « Marquer exaucée sans témoignage », choisi explicitement (jamais déduit d'un
  /// champ vide : un témoignage saisi n'est ainsi jamais perdu sans que le fidèle le sache).
  Future<void> _submit({bool skip = false}) async {
    final l10n = context.l10n;
    final text = _text.text.trim();
    final media = _format.isMedia;
    String? problem;
    if (!skip) {
      if (media && !_keepMedia) {
        if (_recorded == null) {
          problem = l10n.testifyProblemNoMedia;
        } else if (_recorded!.tooLarge) {
          problem = l10n.testifyTooLarge;
        } else if (!_mediaConsent) {
          problem = l10n.testifyProblemConsent;
        }
      } else if (!media && text.length < testimonyMin) {
        problem = l10n.testimonyErrText(testimonyMin);
      }
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      TestimonyDraft? draft;
      if (!skip) {
        var up = _uploaded;
        if (media && _recorded != null && up == null) {
          setState(() => _progress = 0);
          up = await ref.read(impactRepositoryProvider).uploadMedia(_format, _recorded!.path, contentType: _recorded!.mime, onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          });
          _uploaded = up;
        }
        draft = TestimonyDraft(
          text: media ? '' : text,
          anonymous: media ? false : _anonymous,
          thanksNote: _thanks.text,
          city: _city.text,
          publicConsent: _consent,
          format: _format,
          mediaId: media ? up?.id : null,
          consentMedia: _mediaConsent,
        );
      }
      final notifier = ref.read(myPrayersProvider.notifier);
      final id = widget.request.id;
      switch (widget.mode) {
        case TestimonySheetMode.answer:
          await notifier.markAnswered(id, testimony: draft);
        case TestimonySheetMode.create:
          await notifier.writeTestimony(id, draft!, update: false);
        case TestimonySheetMode.edit:
          await notifier.writeTestimony(id, draft!, update: true);
      }
      Haptics.medium();
      unawaited(deleteRecording(_recorded?.path));
      _recorded = null;
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _progress = null;
        _error = intercessionError(context, e);
      });
    }
  }

  /// Voix ou vidéo : enregistrement, consentement obligatoire, pas d'anonymat (la raison est donnée).
  List<Widget> _mediaPanel(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final voice = _format == TestimonyFormat.voice;
    return [
      if (_keepMedia)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(voice ? l10n.testifyKeptVoice : l10n.testifyKeptVideo,
              key: const ValueKey('answer-media-kept'), style: AppText.footnote.tint(c.secondaryLabel)),
        ),
      if (voice)
        VoiceRecorderPanel(key: const ValueKey('answer-voice-recorder'), value: _recorded, onChanged: _recordedChanged, onNotice: (m) => setState(() => _error = m))
      else
        VideoRecorderPanel(key: const ValueKey('answer-video-recorder'), value: _recorded, onChanged: _recordedChanged, onNotice: (m) => setState(() => _error = m)),
      if (!_keepMedia) ...[
        const SizedBox(height: 12),
        _CheckRow(
          key: const ValueKey('answer-media-consent'),
          checked: _mediaConsent,
          label: voice ? l10n.testimonyConsentVoice : l10n.testimonyConsentVideo,
          onTap: () => setState(() => _mediaConsent = !_mediaConsent),
        ),
      ],
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(CupertinoIcons.person_crop_circle_badge_xmark, size: 18, color: c.secondaryLabel),
        const SizedBox(width: 8),
        Expanded(child: Text(l10n.testifyNoAnonymous, key: const ValueKey('answer-no-anonymous'), style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.35))),
      ]),
      const SizedBox(height: 16),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final mq = MediaQuery.of(context);
    final answer = widget.mode == TestimonySheetMode.answer;
    final media = _format.isMedia;
    // Hauteur disponible au-dessus du clavier (poignée et marges de la feuille déduites) : le
    // bouton d'envoi reste toujours visible, seul le formulaire défile
    // (mesures de l'écran : la feuille retire déjà les marges de sécurité de son contexte)
    final screen = MediaQueryData.fromView(View.of(context));
    final available = screen.size.height - screen.viewInsets.bottom - screen.padding.top - screen.padding.bottom - 72;
    final maxHeight = math.max(220.0, math.min(available, mq.size.height * 0.88));
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Flexible(
            child: SingleChildScrollView(
              key: const ValueKey('answer-scroll'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(
                    widget.testify
                        ? l10n.testimonyWrite
                        : (answer ? l10n.prayerMarkAnswered : (widget.mode == TestimonySheetMode.edit ? l10n.testimonyEditTitle : l10n.testimonyWrite)),
                    style: AppText.title2),
                const SizedBox(height: 6),
                Text(answer && !widget.testify ? l10n.testimonyLeadAnswer : l10n.testimonyLead,
                    style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45)),
                if (answer && widget.testify) ...[
                  const SizedBox(height: 6),
                  Text(l10n.prayerTestifyMarksAnswered,
                      key: const ValueKey('testify-marks-answered'), style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
                ],
                const SizedBox(height: 14),
                Semantics(
                  label: l10n.testifyFormatGroup,
                  container: true,
                  child: Segmented<TestimonyFormat>(
                    key: const ValueKey('answer-format'),
                    value: _format,
                    segments: {
                      TestimonyFormat.text: l10n.testifyFormatText,
                      TestimonyFormat.voice: l10n.testifyFormatVoice,
                      TestimonyFormat.video: l10n.testifyFormatVideo,
                    },
                    onChanged: _sending ? (_) {} : _chooseFormat,
                  ),
                ),
                const SizedBox(height: 14),
                if (media)
                  ..._mediaPanel(context)
                else
                  PrayerTextField(key: const ValueKey('answer-text'), controller: _text, placeholder: l10n.testimonyPlaceholder, maxLength: testimonyMax, minLines: 4),
                Text(l10n.testimonyThanks, style: AppText.subheadlineEmphasized),
                const SizedBox(height: 8),
                PrayerTextField(key: const ValueKey('answer-thanks'), controller: _thanks, placeholder: l10n.testimonyThanksHint, maxLength: thanksNoteMax, minLines: 2),
                Text(l10n.testimonyCityLabel, style: AppText.subheadlineEmphasized),
                const SizedBox(height: 8),
                CupertinoTextField(
                  key: const ValueKey('answer-city'),
                  controller: _city,
                  placeholder: l10n.testimonyCityHint,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.addressCity],
                  inputFormatters: [LengthLimitingTextInputFormatter(testimonyCityMax)],
                  padding: const EdgeInsets.all(12),
                  style: AppText.body.tint(c.label),
                  placeholderStyle: AppText.body.tint(c.tertiaryLabel),
                  decoration: BoxDecoration(color: c.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: c.separator)),
                ),
                const SizedBox(height: 6),
                Text(l10n.testimonyCityHelp, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
                const SizedBox(height: 14),
                if (!media)
                  InsetGroup(margin: EdgeInsets.zero, children: [
                    InsetRow(
                      title: l10n.testimonyAnonymous,
                      chevron: false,
                      trailing: CupertinoSwitch(key: const ValueKey('answer-anonymous'), value: _anonymous, activeTrackColor: c.accent, onChanged: (v) => setState(() => _anonymous = v)),
                    ),
                  ]),
                const SizedBox(height: 12),
                _CheckRow(
                  key: const ValueKey('answer-consent'),
                  checked: _consent,
                  boxed: true,
                  label: l10n.testimonyConsent,
                  onTap: () => setState(() => _consent = !_consent),
                ),
                const SizedBox(height: 4),
              ]),
            ),
          ),
          // Pied fixe : erreur, avancement de l'envoi et bouton, toujours visibles
          const SizedBox(height: 12),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(liveRegion: true, child: Text(_error!, key: const ValueKey('answer-error'), style: AppText.footnote.tint(c.label))),
            ),
          if (_progress != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(
                liveRegion: true,
                label: l10n.testifyUploading((_progress! * 100).round()),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ThinProgress(key: const ValueKey('answer-upload-progress'), value: _progress!, height: 6),
                  const SizedBox(height: 4),
                  Text(l10n.testifyUploading((_progress! * 100).round()), style: AppText.caption1.tint(c.secondaryLabel).tabular),
                ]),
              ),
            ),
          PrimaryButton(
            key: const ValueKey('answer-confirm'),
            label: answer ? l10n.prayerTestifySubmit : l10n.testimonySave,
            icon: answer ? CupertinoIcons.checkmark_seal_fill : null,
            loading: _sending,
            onPressed: _submit,
          ),
          // Exaucement depuis la demande : le témoignage reste facultatif, mais ce choix est explicite
          if (answer && !widget.testify)
            CupertinoButton(
              key: const ValueKey('answer-skip'),
              padding: const EdgeInsets.symmetric(vertical: 10),
              minimumSize: const Size(44, 44),
              onPressed: _sending ? null : () => _submit(skip: true),
              child: Text(l10n.testimonySkipAnswer, style: AppText.subheadlineEmphasized.tint(c.accentText)),
            ),
        ]),
      ),
    );
  }
}

/// Case à cocher avec son texte (consentements).
class _CheckRow extends StatelessWidget {
  const _CheckRow({super.key, required this.checked, required this.label, required this.onTap, this.boxed = false});
  final bool checked;
  final String label;
  final VoidCallback onTap;
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(checked ? CupertinoIcons.checkmark_square_fill : CupertinoIcons.square, size: 24, color: checked ? c.accent : c.secondaryLabel),
      const SizedBox(width: 12),
      Expanded(child: Text(label, style: AppText.subheadline.copyWith(height: 1.4))),
    ]);
    return Semantics(
      checked: checked,
      child: Pressable(
        onTap: () {
          Haptics.selection();
          onTap();
        },
        child: boxed
            ? Container(
                padding: const EdgeInsets.all(14),
                decoration: ShapeDecoration(color: c.tertiaryBackground, shape: AppRadius.shape(AppRadius.md)),
                child: row,
              )
            : row,
      ),
    );
  }
}

/// Voix ou vidéo d'un témoignage d'exaucement : petit lecteur de note vocale, ou vidéo (carte
/// verticale, ou ligne « Vidéo · 0:45 » en [compact]) qui s'ouvre en plein écran. Rien pour l'écrit ;
/// un mot d'attente tant que le serveur prépare le fichier.
class PrayerTestimonyMediaView extends StatelessWidget {
  const PrayerTestimonyMediaView({super.key, required this.testimony, this.compact = false});
  final PrayerTestimonyMedia testimony;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = testimony;
    final c = context.colors;
    final l10n = context.l10n;
    if (!t.format.isMedia) return const SizedBox.shrink();
    if (!t.hasMedia) {
      return Text(l10n.testimonyMediaPending, key: const ValueKey('testimony-media-pending'), style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4));
    }
    final p = t.asPlayable;
    if (t.format == TestimonyFormat.voice) return VoiceNotePlayer(key: ValueKey('prayer-voice-${t.media!.id}'), testimony: p);
    if (!compact) {
      return Align(alignment: Alignment.centerLeft, child: VideoTestimonyCard(key: ValueKey('prayer-video-${t.media!.id}'), testimony: p, width: 150, showName: false));
    }
    return Semantics(
      button: true,
      label: l10n.testimonyVideoSemantics(p.displayName, mediaClock(t.media!)),
      excludeSemantics: true,
      child: Pressable(
        key: ValueKey('prayer-video-${t.media!.id}'),
        onTap: () => showVideoTestimony(context, p),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: ShapeDecoration(color: c.fill, shape: AppRadius.shape(AppRadius.md)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(CupertinoIcons.play_circle_fill, size: 26, color: c.accent),
            const SizedBox(width: 8),
            Flexible(
              child: Text('${l10n.testimonyFormatLabelVideo} · ${mediaClock(t.media!)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized.tabular),
            ),
          ]),
        ),
      ),
    );
  }
}

String testimonyStatusLabel(AppLocalizations l10n, PrayerTestimony t) {
  if (!t.publicConsent || t.status == null) return l10n.testimonyPrivate;
  if (t.hidden) return l10n.testimonyHidden;
  return switch (t.status!) {
    TestimonyStatus.pending => l10n.testimonyPending,
    TestimonyStatus.approved => l10n.testimonyPublished,
    TestimonyStatus.rejected => l10n.testimonyRejected,
  };
}

/// Mon témoignage sur une demande exaucée : texte, statut de publication, modifier, supprimer.
class TestimonyCard extends StatelessWidget {
  const TestimonyCard({super.key, required this.testimony, required this.busy, required this.onEdit, required this.onDelete});
  final PrayerTestimony testimony;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final t = testimony;
    return Container(
      key: const ValueKey('prayer-detail-testimony'),
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.lg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(CupertinoIcons.checkmark_seal_fill, size: 18, color: c.accentText),
          const SizedBox(width: 8),
          Expanded(child: Semantics(header: true, child: Text(l10n.testimonyTitle, style: AppText.headline))),
        ]),
        const SizedBox(height: 8),
        if (t.format.isMedia) ...[
          PrayerTestimonyMediaView(testimony: t),
          if (t.text.isNotEmpty) const SizedBox(height: 8),
        ],
        if (t.text.isNotEmpty) Text(t.text, style: AppText.subheadline.copyWith(height: 1.45)),
        if ((t.thanksNote ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(l10n.testimonyThanksLine(t.thanksNote!), style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4, fontStyle: FontStyle.italic)),
        ],
        const SizedBox(height: 10),
        Text(testimonyStatusLabel(l10n, t), key: const ValueKey('testimony-status'), style: AppText.footnoteEmphasized.tint(c.accentText)),
        if (t.status == TestimonyStatus.rejected && (t.rejectionReason ?? '').isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(l10n.prayerReason(t.rejectionReason!), key: const ValueKey('testimony-reason'), style: AppText.footnote.tint(c.secondaryLabel)),
        ],
        Row(children: [
          if (!t.locked)
            CupertinoButton(
              key: const ValueKey('testimony-edit'),
              padding: const EdgeInsets.only(right: 16),
              minimumSize: const Size(44, 44),
              onPressed: busy ? null : onEdit,
              child: Text(l10n.interEdit, style: AppText.subheadlineEmphasized.tint(c.accentText)),
            ),
          CupertinoButton(
            key: const ValueKey('testimony-delete'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: busy ? null : onDelete,
            child: Text(l10n.testimonyDelete, style: AppText.subheadlineEmphasized.tint(c.danger)),
          ),
        ]),
      ]),
    );
  }
}
