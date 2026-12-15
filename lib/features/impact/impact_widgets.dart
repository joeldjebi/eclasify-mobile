import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart' show ApiException;
import '../../core/api/impact.dart';
import '../../core/api/models.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../common/teaching_tiles.dart';

// « Ce message m'a aidé » : bouton, feuille de réponse, section des témoignages et cartes de
// l'accueil. Ton doux, jamais de rouge.

/// Icône de « m'a aidé » (étincelles).
const helpedIcon = CupertinoIcons.sparkles;

/// Touche « Ce message m'a aidé » : connexion demandée à l'invité (flux existant), puis la feuille.
Future<void> openHelped(BuildContext context, WidgetRef ref, Teaching t) async {
  Haptics.light();
  if (!await requireLogin(context, ref, reason: 'dire ce que ce message a fait pour vous')) return;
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
          Icon(helpedIcon, size: 25, color: helped ? c.accentText : c.label),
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

Future<void> showHelpedSheet(BuildContext context, Teaching t) => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colors.secondaryBackground,
      barrierColor: AppColors.barrierStrong,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => HelpedSheet(teaching: t),
    );

/// Contenu de la feuille (utilisable seul dans les tests).
class HelpedSheet extends ConsumerStatefulWidget {
  const HelpedSheet({super.key, required this.teaching});
  final Teaching teaching;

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
  late final ImpactSummary _initial;

  @override
  void initState() {
    super.initState();
    final t = widget.teaching;
    _initial = ref.read(impactOverridesProvider)[t.id] ??
        ref.read(impactSummaryProvider(t.id)).value ??
        ImpactSummary(helpedCount: t.helpedCount ?? 0);
    final mine = _initial.mine;
    if (mine != null) {
      _reasons = [...mine.reasons];
      _text.text = mine.testimony?.text ?? '';
      _anonymous = mine.testimony?.anonymous ?? false;
    }
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  ImpactDraft get _draft => ImpactDraft(reasons: _reasons, testimony: _text.text, anonymous: _anonymous);

  Future<void> _send() async {
    if (_draft.problem != null || _sending) return;
    setState(() {
      _sending = true;
      _notice = null;
    });
    final t = widget.teaching;
    try {
      final r = await ref.read(impactRepositoryProvider).submit(t.id, _draft);
      final base = ref.read(impactOverridesProvider)[t.id] ?? _initial;
      ref.read(impactOverridesProvider.notifier).set(t.id, base.saved(r, _draft));
      Haptics.light();
      if (mounted) setState(() => _done = r);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 401) {
        // Session expirée : on repasse par la connexion
        Navigator.of(context).pop();
        showToast(context, ImpactMessages.login, kind: BannerKind.notice);
        return;
      }
      setState(() => _notice = impactErrorText(e));
    } catch (e) {
      if (mounted) setState(() => _notice = impactErrorText(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _remove() async {
    final ok = await confirmRemoveHelped(context);
    if (!ok || !mounted) return;
    final navigator = Navigator.of(context);
    final removed = await removeHelped(context, ref, widget.teaching);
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
                decoration: BoxDecoration(color: c.opaqueSeparator, borderRadius: BorderRadius.circular(99)),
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
        label: 'Fermer',
        size: 32,
        iconSize: 16,
        background: context.colors.fill,
        onPressed: () => Navigator.of(context).pop(),
      );

  List<Widget> _form(BuildContext context) {
    final c = context.colors;
    final n = _text.text.trim().length;
    final full = _reasons.length >= impactMaxReasons;
    final problem = _draft.problem;
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text('Qu’est-ce que ce message a fait pour vous ?', style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(width: 8),
        _closeButton(context),
      ]),
      const SizedBox(height: 4),
      Text(full ? 'Trois raisons au plus.' : 'Choisissez une à trois raisons.', style: AppText.footnote.tint(c.secondaryLabel)),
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
      const SizedBox(height: 18),
      Text('Racontez en quelques mots (facultatif)', style: AppText.subheadlineEmphasized),
      const SizedBox(height: 8),
      CupertinoTextField(
        key: const ValueKey('testimony-field'),
        controller: _text,
        placeholder: 'Ce que ce message a changé pour vous…',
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
            n > 0 && n < testimonyMinLength ? 'Au moins $testimonyMinLength caractères' : 'Entre $testimonyMinLength et $testimonyMaxLength caractères',
            style: AppText.caption1.tint(c.secondaryLabel),
          ),
        ),
        Text('$n / $testimonyMaxLength',
            key: const ValueKey('testimony-counter'),
            semanticsLabel: '$n caractères sur $testimonyMaxLength',
            style: AppText.caption1.tint(c.secondaryLabel).tabular),
      ]),
      const SizedBox(height: 10),
      MergeSemantics(
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Publier anonymement', style: AppText.body),
              Text('Seul « Un fidèle » apparaîtra.', style: AppText.footnote.tint(c.secondaryLabel)),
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
            child: Text('Lire la charte', style: AppText.footnoteEmphasized.tint(c.accentText)),
          ),
        ]),
      ),
      if (_notice != null) ...[
        const SizedBox(height: 12),
        GentleNotice(text: _notice!),
      ],
      if (problem != null && _reasons.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(problem, style: AppText.footnote.tint(c.secondaryLabel)),
      ],
      const SizedBox(height: 16),
      PrimaryButton(key: const ValueKey('helped-send'), label: 'Envoyer', loading: _sending, onPressed: problem == null ? _send : null),
      if (_initial.helped)
        Center(
          child: CupertinoButton(
            key: const ValueKey('helped-remove'),
            onPressed: _sending ? null : _remove,
            child: Text('Retirer mon « m’a aidé »', style: AppText.subheadlineEmphasized.tint(c.secondaryLabel)),
          ),
        ),
    ];
  }

  Widget _thanks(BuildContext context, ImpactResult r) {
    final c = context.colors;
    final mine = ref.watch(impactOverridesProvider)[widget.teaching.id]?.mine?.testimony;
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
        child: Text(impactThanks(r), key: const ValueKey('helped-thanks'), textAlign: TextAlign.center, style: AppText.title3.copyWith(fontWeight: FontWeight.w700)),
      ),
      const SizedBox(height: 8),
      Text(
        helpedTitle(ref.watch(impactOverridesProvider)[widget.teaching.id]?.helpedCount ?? r.helpedCount),
        textAlign: TextAlign.center,
        style: AppText.subheadline.tint(c.secondaryLabel),
      ),
      if (mine != null) ...[
        const SizedBox(height: 14),
        TestimonyStatusChip(testimony: mine),
      ],
      const SizedBox(height: 20),
      PrimaryButton(label: 'Fermer', onPressed: () => Navigator.of(context).pop()),
    ]);
  }
}

/// Confirmation avant de retirer son « m'a aidé » (et son témoignage).
Future<bool> confirmRemoveHelped(BuildContext context) async {
  final ok = await showCupertinoModalPopup<bool>(
    context: context,
    useRootNavigator: true,
    builder: (s) => CupertinoActionSheet(
      title: const Text('Retirer votre « m’a aidé » ?'),
      message: const Text('Votre témoignage sera retiré lui aussi. Vous pourrez revenir quand vous voulez.'),
      actions: [CupertinoActionSheetAction(onPressed: () => Navigator.pop(s, true), child: const Text('Retirer'))],
      cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(s, false), child: const Text('Annuler')),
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
                Expanded(child: Semantics(header: true, child: Text('Charte des témoignages', style: AppText.title3.copyWith(fontWeight: FontWeight.w700)))),
                RoundIconButton(
                  icon: CupertinoIcons.xmark,
                  label: 'Fermer',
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
            duration: const Duration(milliseconds: 180),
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
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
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
        actions: [CupertinoActionSheetAction(onPressed: () => Navigator.pop(s, 'report'), child: const Text('Signaler'))],
        cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(s), child: const Text('Annuler')),
      ),
    );
    if (action != 'report' || !mounted) return;
    if (!await requireLogin(context, ref, reason: 'signaler ce témoignage') || !mounted) return;
    // Motif en texte libre (l'API le transmet tel quel à l'équipe de l'église)
    const reasons = [
      ('Il dévoile la vie privée de quelqu’un', 'Il dévoile la vie privée de quelqu’un'),
      ('Propos blessants', 'Propos blessants'),
      ('Publicité ou spam', 'Publicité ou spam'),
      ('Autre raison', 'Autre raison'),
    ];
    final reason = await showCupertinoModalPopup<String>(
      context: context,
      useRootNavigator: true,
      builder: (s) => CupertinoActionSheet(
        title: const Text('Signaler ce témoignage'),
        message: const Text('L’équipe de l’église le relira.'),
        actions: [for (final (code, label) in reasons) CupertinoActionSheetAction(onPressed: () => Navigator.pop(s, code), child: Text(label))],
        cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(s), child: const Text('Annuler')),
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
          child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.opaqueSeparator, borderRadius: BorderRadius.circular(99))),
        ),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text(
            s.helpedCount > 0 ? helpedTitle(s.helpedCount) : 'Ce message vous a aidé ?',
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
          PrimaryButton(label: 'Ce message m’a aidé', icon: helpedIcon, height: 48, onPressed: () => openHelped(context, ref, t))
        else
          _MyImpactCard(teaching: t, mine: mine),
        const SizedBox(height: 22),
        if (_items.isNotEmpty) ...[
          Text('Témoignages', style: AppText.headline.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final item in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TestimonyQuoteCard(testimony: item, now: widget.now, onMore: () => _report(item)),
            ),
        ] else if (!_loading && !_failed)
          Text('Aucun témoignage publié pour l’instant. Le vôtre pourrait encourager quelqu’un.',
              style: AppText.subheadline.tint(c.secondaryLabel)),
        if (_failed)
          GentleNotice(text: 'Les témoignages n’ont pas pu s’afficher. Tirez vers le bas ou réessayez dans un instant.'),
        if (_loading)
          const Padding(padding: EdgeInsets.all(12), child: Center(child: CupertinoActivityIndicator()))
        else if (_cursor != null || _failed)
          Center(
            child: CupertinoButton(
              key: const ValueKey('testimonies-more'),
              onPressed: () => _load(more: !_failed || _items.isNotEmpty),
              child: Text(_failed ? 'Réessayer' : 'Voir plus', style: AppText.subheadlineEmphasized.tint(c.accentText)),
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
          Expanded(child: Text('Ce message vous a aidé', style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w700))),
        ]),
        if (mine.reasons.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(reasonsShort(mine.reasons), style: AppText.footnote.tint(c.secondaryLabel)),
        ],
        if (testimony != null) ...[
          const SizedBox(height: 10),
          Text('« ${testimony.text} »', maxLines: 4, overflow: TextOverflow.ellipsis, style: AppText.subheadline.copyWith(fontStyle: FontStyle.italic, height: 1.4)),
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
            child: Text(testimony == null ? 'Ajouter un témoignage' : 'Modifier', style: AppText.subheadlineEmphasized.tint(c.accentText)),
          ),
          CupertinoButton(
            key: const ValueKey('my-impact-remove'),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: const Size(44, 44),
            onPressed: () async {
              if (await confirmRemoveHelped(context) && context.mounted) await removeHelped(context, ref, teaching);
            },
            child: Text('Retirer', style: AppText.subheadlineEmphasized.tint(c.secondaryLabel)),
          ),
        ]),
      ]),
    );
  }
}

/// Carte citation d'un témoignage publié (sous la prédication).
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
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      decoration: ShapeDecoration(color: c.background, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Semantics(
            label: 'Témoignage de ${t.displayName}${when.isEmpty ? '' : ', $when'} : ${t.text}',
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
              Text([t.displayName, when].where((s) => s.isNotEmpty).join(' · '), style: AppText.footnote.tint(c.secondaryLabel)),
            ]),
          ),
        ),
        if (onMore != null)
          CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: onMore,
            child: Icon(CupertinoIcons.ellipsis, size: 20, color: c.secondaryLabel, semanticLabel: 'Plus d’options sur ce témoignage'),
          ),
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
      label: '${helpedTitle(s.helpedCount)}${parts.isEmpty ? '' : ', $parts'}. Voir les témoignages',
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

/// Pastille d'un besoin (« Pour ce que vous vivez »).
class NeedPill extends StatelessWidget {
  const NeedPill({super.key, required this.need, required this.onTap});
  final Need need;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: need.label,
      excludeSemantics: true,
      child: Pressable(
        haptic: true,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: StadiumBorder(side: BorderSide(color: c.separator, width: 0.5))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(needIcon(need.icon), size: 17, color: c.accentText),
            const SizedBox(width: 7),
            Text((need.shortLabel ?? '').trim().isEmpty ? need.label : need.shortLabel!,
                maxLines: 1, style: AppText.subheadline.copyWith(fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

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

    return Semantics(
      button: teaching != null,
      label: 'Témoignage de ${t.displayName} : ${t.text}${t.reasons.isEmpty ? '' : '. ${reasonsShort(t.reasons)}'}'
          '${teaching == null ? '' : '. Message : ${teaching.title}, ${teaching.preacher.fullName}'}',
      excludeSemantics: true,
      child: Pressable(
        scale: 0.98,
        onTap: teaching == null ? null : open,
        child: Container(
          width: width,
          padding: const EdgeInsets.all(14),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator, width: 0.5))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(CupertinoIcons.quote_bubble_fill, size: 20, color: c.accentText),
            const SizedBox(height: 8),
            Expanded(
              child: Text(
                '« ${t.text} »',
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
