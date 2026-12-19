import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/i18n.dart';
import '../../core/prayer/intercession_models.dart';
import '../../core/prayer/prayer_models.dart';
import '../../core/prayer/prayer_state.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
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
  late final _text = TextEditingController(text: widget.request.testimony?.text ?? '');
  late final _thanks = TextEditingController(text: widget.request.testimony?.thanksNote ?? '');
  late bool _anonymous = widget.request.testimony?.anonymous ?? widget.request.anonymous;
  late bool _consent = widget.request.testimony?.publicConsent ?? false;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    _thanks.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    final text = _text.text.trim();
    final answer = widget.mode == TestimonySheetMode.answer;
    // Exaucement : le témoignage est facultatif ; sinon il doit être complet
    final skip = answer && !widget.testify && text.isEmpty;
    if (!skip && text.length < testimonyMin) {
      setState(() => _error = l10n.testimonyErrText(testimonyMin));
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final draft = skip ? null : TestimonyDraft(text: text, anonymous: _anonymous, thanksNote: _thanks.text, publicConsent: _consent);
    final notifier = ref.read(myPrayersProvider.notifier);
    final id = widget.request.id;
    try {
      switch (widget.mode) {
        case TestimonySheetMode.answer:
          await notifier.markAnswered(id, testimony: draft);
        case TestimonySheetMode.create:
          await notifier.writeTestimony(id, draft!, update: false);
        case TestimonySheetMode.edit:
          await notifier.writeTestimony(id, draft!, update: true);
      }
      Haptics.medium();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = intercessionError(context, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final answer = widget.mode == TestimonySheetMode.answer;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.82),
        child: SingleChildScrollView(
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
            PrayerTextField(key: const ValueKey('answer-text'), controller: _text, placeholder: l10n.testimonyPlaceholder, maxLength: testimonyMax, minLines: 4),
            Text(l10n.testimonyThanks, style: AppText.subheadlineEmphasized),
            const SizedBox(height: 8),
            PrayerTextField(key: const ValueKey('answer-thanks'), controller: _thanks, placeholder: l10n.testimonyThanksHint, maxLength: thanksNoteMax, minLines: 2),
            InsetGroup(margin: EdgeInsets.zero, children: [
              InsetRow(
                title: l10n.testimonyAnonymous,
                chevron: false,
                trailing: CupertinoSwitch(key: const ValueKey('answer-anonymous'), value: _anonymous, activeTrackColor: c.accent, onChanged: (v) => setState(() => _anonymous = v)),
              ),
            ]),
            const SizedBox(height: 12),
            Semantics(
              checked: _consent,
              child: Pressable(
                key: const ValueKey('answer-consent'),
                onTap: () {
                  Haptics.selection();
                  setState(() => _consent = !_consent);
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: ShapeDecoration(color: c.tertiaryBackground, shape: AppRadius.shape(AppRadius.md)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(_consent ? CupertinoIcons.checkmark_square_fill : CupertinoIcons.square, size: 24, color: _consent ? c.accent : c.secondaryLabel),
                    const SizedBox(width: 12),
                    Expanded(child: Text(l10n.testimonyConsent, style: AppText.subheadline.copyWith(height: 1.4))),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(liveRegion: true, child: Text(_error!, key: const ValueKey('answer-error'), style: AppText.footnote.tint(c.label))),
              ),
            PrimaryButton(
              key: const ValueKey('answer-confirm'),
              label: widget.testify ? l10n.prayerTestifySubmit : (answer ? l10n.testimonyConfirmAnswer : l10n.testimonySave),
              icon: answer ? CupertinoIcons.checkmark_seal_fill : null,
              loading: _sending,
              onPressed: _submit,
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
        Text(t.text, style: AppText.subheadline.copyWith(height: 1.45)),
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
