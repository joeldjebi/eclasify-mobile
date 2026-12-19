import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/prayer/intercession_models.dart';
import '../../core/prayer/intercession_state.dart';
import '../../core/prayer/prayer_models.dart';
import '../../core/prayer/prayer_state.dart';
import '../../ui/page.dart';
import '../../ui/spinner.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import 'intercession_widgets.dart';
import 'prayer_widgets.dart';
import 'testimony_widgets.dart' show PrayerTestimonyMediaView;

/// Sélecteur d'heure (remplacé dans les tests) : renvoie « HH:mm » ou null si annulé.
final timePickerProvider = Provider<Future<String?> Function(BuildContext context, String initial)>((_) => _pickTime);

Future<String?> _pickTime(BuildContext context, String initial) async {
  final parts = initial.split(':');
  var value = DateTime(2000, 1, 1, int.tryParse(parts.first) ?? 7, parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0);
  final l10n = context.l10n;
  final ok = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (d) => Container(
      height: 300,
      color: d.colors.sheetBackground,
      child: SafeArea(
        top: false,
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            CupertinoButton(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
            CupertinoButton(onPressed: () => Navigator.pop(d, true), child: Text(l10n.commonOk)),
          ]),
          Expanded(
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.time,
              use24hFormat: true,
              initialDateTime: value,
              onDateTimeChanged: (v) => value = v,
            ),
          ),
        ]),
      ),
    ),
  );
  if (ok != true) return null;
  return '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}

bool _isHttps(String url) {
  final u = Uri.tryParse(url.trim());
  return u != null && u.scheme == 'https' && u.host.isNotEmpty;
}

/// Espace intercesseur : candidature, état de la validation, puis (si validé) « Sujets à porter »
/// et « Mes engagements ».
class IntercessorScreen extends ConsumerStatefulWidget {
  const IntercessorScreen({super.key, this.initialTab = IntercessorTab.subjects});
  final IntercessorTab initialTab;

  @override
  ConsumerState<IntercessorScreen> createState() => _IntercessorScreenState();
}

enum IntercessorTab { subjects, commitments }

class _IntercessorScreenState extends ConsumerState<IntercessorScreen> {
  late IntercessorTab _tab = widget.initialTab;
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final me = ref.watch(meProvider);
    final profile = me == null ? null : ref.watch(intercessorProfileProvider);
    final p = profile?.value;
    final verified = p?.verified == true && !_editing;

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: Text(l10n.interSpaceTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
        const SizedBox(height: 4),
        Text(l10n.interSpaceLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
      ]),
    );

    Widget body;
    if (me == null) {
      body = PinnedScrollBody(storageKey: 'inter-guest', slivers: [
        SliverToBoxAdapter(
          child: EmptyState(
            icon: CupertinoIcons.lock_fill,
            title: l10n.prayerMineGuestTitle,
            action: l10n.prayerSignIn,
            onAction: () => context.push('/login'),
          ),
        ),
      ]);
    } else if (profile!.isLoading && p == null) {
      body = const PinnedScrollBody(storageKey: 'inter-loading', slivers: [SliverToBoxAdapter(child: PrayerListSkeleton(count: 2))]);
    } else if (profile.hasError && p == null) {
      body = PinnedScrollBody(storageKey: 'inter-error', slivers: [
        SliverToBoxAdapter(child: ErrorView(error: profile.error!, onRetry: () => ref.invalidate(intercessorProfileProvider))),
      ]);
    } else if (p == null) {
      body = PinnedScrollBody(storageKey: 'inter-apply', slivers: [
        SliverToBoxAdapter(child: _Intro(child: _ProfileForm(profile: null, onDone: () {}))),
      ]);
    } else if (_editing) {
      body = PinnedScrollBody(storageKey: 'inter-edit', slivers: [
        SliverToBoxAdapter(child: _ProfileForm(profile: p, onDone: () => setState(() => _editing = false), onCancel: () => setState(() => _editing = false))),
      ]);
    } else if (!p.verified) {
      body = PinnedScrollBody(storageKey: 'inter-status', onRefresh: () async => ref.invalidate(intercessorProfileProvider), slivers: [
        SliverToBoxAdapter(child: _StatusView(profile: p, onEdit: () => setState(() => _editing = true))),
      ]);
    } else {
      body = _tab == IntercessorTab.subjects
          ? _SubjectsTab(profile: p, onEdit: () => setState(() => _editing = true))
          : _CommitmentsTab(profile: p, onEdit: () => setState(() => _editing = true));
    }

    return FixedHeaderPage(
      header: header,
      tabs: verified
          ? Padding(
              key: const ValueKey('inter-tabs'),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Segmented<IntercessorTab>(
                value: _tab,
                segments: {IntercessorTab.subjects: l10n.interTabSubjects, IntercessorTab.commitments: l10n.interTabCommitments},
                onChanged: (t) => setState(() => _tab = t),
              ),
            )
          : const SizedBox(height: 4),
      body: body,
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.lg)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(CupertinoIcons.hand_raised_fill, size: 22, color: c.accentText),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.interIntroTitle, style: AppText.headline),
                const SizedBox(height: 4),
                Text(l10n.interIntroText, style: AppText.subheadline.copyWith(height: 1.45)),
              ]),
            ),
          ]),
        ),
        child,
      ]),
    );
  }
}

/// Étiquette d'un champ.
class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Semantics(header: true, child: Text(text, style: AppText.subheadlineEmphasized)),
      );
}

Widget _field(BuildContext context, TextEditingController ctrl, String placeholder, {Key? key, int minLines = 1, int? maxLength, bool enabled = true, TextInputType? type}) {
  final c = context.colors;
  return CupertinoTextField(
    key: key,
    controller: ctrl,
    placeholder: placeholder,
    enabled: enabled,
    minLines: minLines,
    maxLines: minLines == 1 ? 1 : 8,
    maxLength: maxLength,
    keyboardType: type ?? (minLines > 1 ? TextInputType.multiline : TextInputType.text),
    textCapitalization: type == TextInputType.url ? TextCapitalization.none : TextCapitalization.sentences,
    autocorrect: type != TextInputType.url,
    padding: const EdgeInsets.all(12),
    style: AppText.body.tint(enabled ? c.label : c.secondaryLabel),
    placeholderStyle: AppText.body.tint(c.tertiaryLabel),
    decoration: BoxDecoration(color: c.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: c.separator)),
  );
}

/// Candidature (profil nul) ou modification (nom et église figés, seuls la présentation et la photo changent).
class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.profile, required this.onDone, this.onCancel});
  final Intercessor? profile;
  final VoidCallback onDone;
  final VoidCallback? onCancel;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _name = TextEditingController(text: widget.profile?.displayName ?? '');
  late final _bio = TextEditingController(text: widget.profile?.bio ?? '');
  late final _photo = TextEditingController(text: widget.profile?.photoUrl ?? '');
  String? _churchId;
  bool _sending = false;
  String? _error;

  bool get _edit => widget.profile != null;

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _photo.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    final name = _name.text.trim();
    final photo = _photo.text.trim();
    String? problem;
    if (!_edit && (name.length < intercessorNameMin || name.length > intercessorNameMax)) {
      problem = l10n.interErrName;
    } else if (photo.isNotEmpty && !_isHttps(photo)) {
      problem = l10n.interErrPhoto;
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final notifier = ref.read(intercessorProfileProvider.notifier);
    try {
      if (_edit) {
        await notifier.saveProfile(bio: _bio.text, photoUrl: photo);
      } else {
        await notifier.apply(IntercessorDraft(displayName: name, bio: _bio.text, photoUrl: photo, organizationId: _churchId));
      }
      if (!mounted) return;
      showBanner(context, _edit ? l10n.interSaved : l10n.interApplied, kind: BannerKind.success);
      widget.onDone();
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
    final churches = _edit ? const <PrayerChurch>[] : (ref.watch(prayerChurchesProvider).value ?? const <PrayerChurch>[]);
    final resubmit = widget.profile?.status == IntercessorStatus.rejected;
    return Padding(
      padding: EdgeInsets.fromLTRB(_edit ? 16 : 0, _edit ? 4 : 0, _edit ? 16 : 0, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_edit) Text(l10n.interEditTitle, style: AppText.title2),
        _FieldLabel(l10n.interFieldName),
        _field(context, _name, l10n.interFieldNameHint, key: const ValueKey('inter-name'), maxLength: intercessorNameMax, enabled: !_edit),
        _FieldLabel(l10n.interFieldBio),
        PrayerTextField(key: const ValueKey('inter-bio'), controller: _bio, placeholder: l10n.interFieldBioHint, maxLength: intercessorBioMax, minLines: 4),
        _FieldLabel(l10n.interFieldPhoto),
        _field(context, _photo, 'https://…', key: const ValueKey('inter-photo'), type: TextInputType.url),
        if (!_edit && churches.isNotEmpty) ...[
          _FieldLabel(l10n.interFieldChurch),
          InsetGroup(margin: EdgeInsets.zero, children: [
            for (final (id, name) in [(null as String?, l10n.interNoChurch), for (final ch in churches) (ch.id as String?, ch.name)])
              InsetRow(
                key: ValueKey('inter-church-${id ?? 'none'}'),
                title: name,
                chevron: false,
                trailing: _churchId == id ? Icon(CupertinoIcons.checkmark_alt, size: 20, color: c.accentText) : const SizedBox(width: 20),
                onTap: () => setState(() => _churchId = id),
              ),
          ]),
        ],
        if (_edit && widget.profile!.church != null) ...[
          _FieldLabel(l10n.interFieldChurch),
          Text(widget.profile!.church!.name, style: AppText.subheadline.tint(c.secondaryLabel)),
        ],
        const SizedBox(height: 16),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(liveRegion: true, child: Text(_error!, key: const ValueKey('inter-error-text'), style: AppText.footnote.tint(c.label).copyWith(height: 1.35))),
          ),
        PrimaryButton(
          key: const ValueKey('inter-submit'),
          label: !_edit ? l10n.interSubmitApply : (resubmit ? l10n.interResubmit : l10n.interSaveProfile),
          loading: _sending,
          onPressed: _submit,
        ),
        if (widget.onCancel != null)
          Center(
            child: CupertinoButton(
              onPressed: _sending ? null : widget.onCancel,
              child: Text(l10n.commonCancel, style: AppText.subheadlineEmphasized.tint(c.secondaryLabel)),
            ),
          ),
      ]),
    );
  }
}

/// PENDING, REJECTED (motif) ou SUSPENDED (motif).
class _StatusView extends StatelessWidget {
  const _StatusView({required this.profile, required this.onEdit});
  final Intercessor profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final (icon, title, text) = switch (profile.status) {
      IntercessorStatus.rejected => (CupertinoIcons.info_circle_fill, l10n.interRejectedTitle, l10n.interRejectedText),
      IntercessorStatus.suspended => (CupertinoIcons.pause_circle_fill, l10n.interSuspendedTitle, l10n.interSuspendedText),
      _ => (CupertinoIcons.hourglass, l10n.interPendingTitle, l10n.interPendingText),
    };
    final note = profile.verificationNote;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          key: ValueKey('inter-status-${profile.status.api}'),
          padding: const EdgeInsets.all(16),
          decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 22, color: c.accentText),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: AppText.headline)),
            ]),
            const SizedBox(height: 8),
            Text(text, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45)),
            if ((note ?? '').isNotEmpty && profile.status != IntercessorStatus.pending) ...[
              const SizedBox(height: 10),
              Text(l10n.interReason(note!), key: const ValueKey('inter-note'), style: AppText.subheadlineEmphasized.copyWith(height: 1.4)),
            ],
          ]),
        ),
        const SizedBox(height: 14),
        _ProfileSummary(profile: profile),
        const SizedBox(height: 14),
        SecondaryButton(key: const ValueKey('inter-edit'), label: l10n.interEditProfile, onPressed: onEdit),
      ]),
    );
  }
}

class _ProfileSummary extends StatelessWidget {
  const _ProfileSummary({required this.profile, this.onEdit});
  final Intercessor profile;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
      child: Row(children: [
        Avatar(seed: profile.id, name: profile.displayName, imageUrl: profile.photoUrl, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(profile.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
            if (profile.church != null) Text(profile.church!.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
            if (profile.verified)
              Text(
                [l10n.interStats(profile.stats.activeCommitments, profile.stats.checkIns), if (profile.stats.attendanceRate != null) l10n.interAttendancePct(profile.stats.attendanceRate!)].join(' · '),
                key: const ValueKey('inter-stats'),
                style: AppText.caption1.tint(c.accentText),
              ),
          ]),
        ),
        if (onEdit != null)
          CupertinoButton(
            key: const ValueKey('inter-edit'),
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            onPressed: onEdit,
            child: Text(l10n.interEdit, style: AppText.subheadlineEmphasized.tint(c.accentText)),
          ),
      ]),
    );
  }
}

// ── Sujets à porter ──

class _SubjectsTab extends ConsumerWidget {
  const _SubjectsTab({required this.profile, required this.onEdit});
  final Intercessor profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(subjectsProvider);
    final notifier = ref.read(subjectsProvider.notifier);
    final need = ref.watch(subjectNeedFilterProvider);
    final needs = ref.watch(prayerNeedsProvider).value ?? const <PrayerNeed>[];
    final mine = {for (final c in ref.watch(commitmentsProvider).value ?? const <IntercessionCommitment>[]) if (c.active) c.subject.id: c};
    return PinnedScrollBody(
      storageKey: 'inter-subjects',
      onRefresh: () => notifier.refresh(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _ProfileSummary(profile: profile, onEdit: onEdit),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: CupertinoButton(
                  key: const ValueKey('inter-public-page'),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 40),
                  onPressed: () => context.push('/intercessors/${profile.id}'),
                  child: Text(l10n.interPublicPage, style: AppText.subheadlineEmphasized.tint(context.colors.accentText)),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: CupertinoButton(
                  key: const ValueKey('inter-wallet'),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 40),
                  onPressed: () => context.push('/intercession/wallet'),
                  child: Text(l10n.interWalletLink, style: AppText.subheadlineEmphasized.tint(context.colors.accentText)),
                ),
              ),
            ]),
          ),
        ),
        if (needs.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ChipsRow(key: const ValueKey('subject-needs'), children: [
                FilterPill(label: l10n.interNeedAll, selected: need == null, onTap: () => ref.read(subjectNeedFilterProvider.notifier).set(null)),
                for (final n in needs) FilterPill(label: n.label, selected: need == n.slug, onTap: () => ref.read(subjectNeedFilterProvider.notifier).set(n.slug)),
              ]),
            ),
          ),
        if (state.loading)
          const SliverToBoxAdapter(child: PrayerListSkeleton())
        else if (state.error != null)
          SliverToBoxAdapter(child: ErrorView(error: state.error!, onRetry: notifier.refresh))
        else if (state.items.isEmpty)
          SliverToBoxAdapter(child: EmptyState(icon: CupertinoIcons.hand_raised, title: l10n.interSubjectsEmpty, message: l10n.interSubjectsEmptyText))
        else ...[
          SliverList.builder(
            itemCount: state.items.length,
            itemBuilder: (context, i) {
              if (i >= state.items.length - 3) WidgetsBinding.instance.addPostFrameCallback((_) => notifier.loadMore());
              final s = state.items[i];
              return Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: _SubjectCard(subject: s, mine: mine[s.id]));
            },
          ),
          if (state.loadingMore) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(16), child: AppSpinner())),
        ],
      ],
    );
  }
}

class _SubjectCard extends ConsumerWidget {
  const _SubjectCard({required this.subject, this.mine});
  final IntercessionSubject subject;
  final IntercessionCommitment? mine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final s = subject;
    final date = s.createdAt == null ? null : prayerDate(context, s.createdAt!);
    final capacity = s.maxIntercessors > 0 ? l10n.interCapacity(s.committedCount, s.maxIntercessors) : null;
    return Container(
      key: ValueKey('subject-${s.id}'),
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text([if (s.need != null) s.need!.label, l10n.interSubjectBy(s.displayName), ?date].join(' · '),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
          ),
        ]),
        const SizedBox(height: 8),
        Text(s.text, style: AppText.subheadline.copyWith(height: 1.45)),
        const SizedBox(height: 10),
        Row(children: [
          Icon(CupertinoIcons.person_2_fill, size: 14, color: c.secondaryLabel),
          const SizedBox(width: 6),
          Expanded(child: Text(capacity ?? '', key: ValueKey('capacity-${s.id}'), style: AppText.footnote.tint(c.secondaryLabel))),
          if (s.full && mine == null)
            Container(
              key: ValueKey('full-${s.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: ShapeDecoration(color: c.background, shape: StadiumBorder(side: BorderSide(color: c.separator))),
              child: Text(l10n.interFull, style: AppText.caption1Emphasized.tint(c.secondaryLabel)),
            ),
        ]),
        const SizedBox(height: 12),
        if (mine != null) ...[
          Text(l10n.interYouPray, style: AppText.footnoteEmphasized.tint(c.accentText)),
          const SizedBox(height: 4),
          Text(scheduleText(l10n, mine!.mode, mine!.days, mine!.times), style: AppText.footnote.tint(c.secondaryLabel)),
          const SizedBox(height: 8),
          SecondaryButton(key: ValueKey('edit-${s.id}'), label: l10n.interEdit, onPressed: () => showCommitSheet(context, subject: s, existing: mine)),
        ] else
          PrimaryButton(
            key: ValueKey('commit-${s.id}'),
            label: l10n.interGo,
            icon: CupertinoIcons.hand_raised_fill,
            height: 48,
            onPressed: s.full ? null : () => showCommitSheet(context, subject: s),
          ),
      ]),
    );
  }
}

// ── Mes engagements ──

class _CommitmentsTab extends ConsumerWidget {
  const _CommitmentsTab({required this.profile, required this.onEdit});
  final Intercessor profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(commitmentsProvider);
    final notifier = ref.read(commitmentsProvider.notifier);
    final list = async.value;
    final active = [for (final x in list ?? const <IntercessionCommitment>[]) if (x.active) x];
    final done = [for (final x in list ?? const <IntercessionCommitment>[]) if (!x.active) x];
    // Les exaucés d'abord parmi les terminés
    done.sort((a, b) => (b.subject.answered ? 1 : 0) - (a.subject.answered ? 1 : 0));
    Widget section(String title) => SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
            child: Semantics(header: true, child: Text(title, style: AppText.headline)),
          ),
        );
    return PinnedScrollBody(
      storageKey: 'inter-commitments',
      onRefresh: () => notifier.refresh(),
      slivers: [
        if (list == null && async.isLoading)
          const SliverToBoxAdapter(child: PrayerListSkeleton())
        else if (list == null)
          SliverToBoxAdapter(child: ErrorView(error: async.error ?? 'error', onRetry: () => ref.invalidate(commitmentsProvider)))
        else if (list.isEmpty)
          SliverToBoxAdapter(child: EmptyState(icon: CupertinoIcons.heart, title: l10n.interCommitmentsEmpty, message: l10n.interCommitmentsEmptyText))
        else ...[
          if (active.isNotEmpty) section(l10n.interSectionActive),
          SliverList.builder(
            itemCount: active.length,
            itemBuilder: (_, i) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: CommitmentCard(commitment: active[i])),
          ),
          if (done.isNotEmpty) section(l10n.interSectionDone),
          SliverList.builder(
            itemCount: done.length,
            itemBuilder: (_, i) => Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: CommitmentCard(commitment: done[i])),
          ),
        ],
      ],
    );
  }
}

class CommitmentCard extends ConsumerStatefulWidget {
  const CommitmentCard({super.key, required this.commitment});
  final IntercessionCommitment commitment;

  @override
  ConsumerState<CommitmentCard> createState() => _CommitmentCardState();
}

class _CommitmentCardState extends ConsumerState<CommitmentCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String? done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && done != null) showBanner(context, done, kind: BannerKind.success);
    } catch (e) {
      if (mounted) showBanner(context, intercessionError(context, e), kind: BannerKind.notice);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _withdraw() async {
    final l10n = context.l10n;
    final yes = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: Text(l10n.interWithdrawTitle),
        content: Text(l10n.interWithdrawBody),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
          CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(l10n.interWithdrawYes)),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _run(() => ref.read(commitmentsProvider.notifier).withdraw(widget.commitment.id), l10n.interWithdrawn);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final m = widget.commitment;
    final s = m.subject;
    final answered = s.answered || m.endReason == 'ANSWERED';
    final att = m.attendance;
    final endText = m.active ? null : endReasonLabel(l10n, m.endReason);
    return Container(
      key: ValueKey('commitment-${m.id}'),
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: answered ? c.accentSoft : c.secondaryBackground,
        shape: AppRadius.shape(AppRadius.lg),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(m.requestRemoved ? l10n.interRequestRemoved : [if (s.need != null) s.need!.label, l10n.interSubjectBy(s.displayName)].join(' · '),
                key: ValueKey('subject-line-${m.id}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
          ),
          const SizedBox(width: 8),
          Flexible(child: CommitStatusPill(m.status)),
        ]),
        if (answered) ...[
          const SizedBox(height: 8),
          Row(key: ValueKey('answered-${m.id}'), children: [
            Icon(CupertinoIcons.checkmark_seal_fill, size: 18, color: c.accentText),
            const SizedBox(width: 6),
            Expanded(child: Text(l10n.interAnsweredBanner, style: AppText.subheadlineEmphasized.tint(c.accentText))),
          ]),
        ],
        if (!m.requestRemoved) ...[
          const SizedBox(height: 8),
          Text(s.text, maxLines: m.active ? 50 : 4, overflow: TextOverflow.ellipsis, style: AppText.subheadline.copyWith(height: 1.45)),
        ],
        if (answered && s.testimony != null) ...[
          const SizedBox(height: 10),
          Container(
            key: ValueKey('commit-testimony-${m.id}'),
            padding: const EdgeInsets.all(12),
            decoration: ShapeDecoration(color: c.background, shape: AppRadius.shape(AppRadius.md)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.interCommitTestimony, style: AppText.footnoteEmphasized.tint(c.accentText)),
              const SizedBox(height: 4),
              if (s.testimony!.format.isMedia) ...[
                PrayerTestimonyMediaView(testimony: s.testimony!),
                if (s.testimony!.text.isNotEmpty) const SizedBox(height: 8),
              ],
              if (s.testimony!.text.isNotEmpty) Text(s.testimony!.text, style: AppText.subheadline.copyWith(height: 1.45)),
              if ((s.testimony!.thanksNote ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(l10n.interCommitThanks, style: AppText.footnoteEmphasized.tint(c.accentText)),
                const SizedBox(height: 4),
                Text(s.testimony!.thanksNote!, style: AppText.subheadline.copyWith(height: 1.45, fontStyle: FontStyle.italic)),
              ],
            ]),
          ),
        ],
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(CupertinoIcons.clock, size: 14, color: c.secondaryLabel),
          const SizedBox(width: 8),
          Expanded(child: Text(scheduleText(l10n, m.mode, m.days, m.times), style: AppText.footnote.tint(c.label).copyWith(height: 1.35))),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Icon(CupertinoIcons.hand_raised_fill, size: 14, color: c.accentText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(att != null && !att.isEmpty ? attendanceSummary(l10n, att) : l10n.interCheckInsCount(m.checkInsCount),
                key: ValueKey('checkins-${m.id}'), style: AppText.footnoteEmphasized.tint(c.accentText).copyWith(height: 1.35)),
          ),
        ]),
        if (endText != null) ...[
          const SizedBox(height: 6),
          Text(endText, key: ValueKey('end-reason-${m.id}'), style: AppText.footnoteEmphasized.tint(c.secondaryLabel)),
        ],
        if (m.active) ...[
          const SizedBox(height: 12),
          if (m.todaySlots.isEmpty)
            PrimaryButton(
              key: ValueKey('checkin-${m.id}'),
              label: m.checkedInToday ? l10n.interCheckedToday : l10n.interCheckIn,
              icon: m.checkedInToday ? CupertinoIcons.checkmark_alt : CupertinoIcons.hand_raised_fill,
              height: 48,
              loading: _busy,
              onPressed: m.checkedInToday ? null : () => _run(() async => ref.read(commitmentsProvider.notifier).checkIn(m.id), l10n.interCheckedThanks),
            )
          else
            for (final slot in m.todaySlots) _SlotRow(commitmentId: m.id, slot: slot, busy: _busy, onCheckIn: () => _run(() async => ref.read(commitmentsProvider.notifier).checkIn(m.id, time: slot.time), l10n.interCheckedThanks)),
          Row(children: [
            Expanded(
              child: CupertinoButton(
                key: ValueKey('change-${m.id}'),
                minimumSize: const Size(44, 44),
                onPressed: _busy ? null : () => showCommitSheet(context, subject: s, existing: m),
                child: Text(l10n.interEdit, style: AppText.subheadlineEmphasized.tint(c.accentText)),
              ),
            ),
            Expanded(
              child: CupertinoButton(
                key: ValueKey('withdraw-${m.id}'),
                minimumSize: const Size(44, 44),
                onPressed: _busy ? null : _withdraw,
                child: Text(l10n.interWithdraw, style: AppText.subheadlineEmphasized.tint(c.danger)),
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}

/// Un créneau du jour : heure, état (prié, manqué, à venir) et « J'ai prié » tant qu'il n'est pas pointé.
class _SlotRow extends StatelessWidget {
  const _SlotRow({required this.commitmentId, required this.slot, required this.busy, required this.onCheckIn});
  final String commitmentId;
  final PrayerSlot slot;
  final bool busy;
  final VoidCallback onCheckIn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final prayed = slot.state == SlotState.prayed;
    final missed = slot.state == SlotState.missed;
    return Padding(
      key: ValueKey('slot-$commitmentId-${slot.time}'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Icon(slotStateIcon(slot.state), size: 20, color: prayed ? c.accentText : c.secondaryLabel),
        const SizedBox(width: 10),
        Text(slot.time, style: AppText.body.tabular.tint(missed ? c.secondaryLabel : c.label)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(slot.state == SlotState.upcoming && !slot.open ? l10n.interSlotOpensSoon(slot.time) : slotStateLabel(l10n, slot.state),
              key: ValueKey('slot-label-$commitmentId-${slot.time}'), style: AppText.footnote.tint(prayed ? c.accentText : c.secondaryLabel)),
        ),
        if (!prayed && !missed && slot.open)
          CupertinoButton(
            key: ValueKey('checkin-$commitmentId-${slot.time}'),
            color: c.accent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            minimumSize: const Size(0, 40),
            onPressed: busy ? null : onCheckIn,
            child: Text(l10n.interPrayedSlot, style: AppText.subheadlineEmphasized.tint(c.onAccent)),
          ),
      ]),
    );
  }
}

// ── « Je vais prier » ──

/// Feuille « Je vais prier » (création) ou « Modifier mon engagement » ([existing]).
Future<void> showCommitSheet(BuildContext context, {required IntercessionSubject subject, IntercessionCommitment? existing}) async {
  final done = await showAppSheet<bool>(context, _CommitSheet(subject: subject, existing: existing));
  if (done == true && context.mounted) {
    showBanner(context, existing == null ? context.l10n.interCommitted : context.l10n.interCommitUpdated, kind: BannerKind.success);
  }
}

class _CommitSheet extends ConsumerStatefulWidget {
  const _CommitSheet({required this.subject, this.existing});
  final IntercessionSubject subject;
  final IntercessionCommitment? existing;

  @override
  ConsumerState<_CommitSheet> createState() => _CommitSheetState();
}

class _CommitSheetState extends ConsumerState<_CommitSheet> {
  late CommitMode _mode = widget.existing?.mode ?? CommitMode.once;
  late int _days = widget.existing?.days ?? 7;
  late List<String> _times = [...(widget.existing?.times.isNotEmpty == true ? widget.existing!.times : const ['20:00'])];
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(int? index) async {
    final picked = await ref.read(timePickerProvider)(context, index == null ? '20:00' : _times[index]);
    if (picked == null || !mounted) return;
    setState(() {
      if (index == null) {
        if (!_times.contains(picked)) _times.add(picked);
      } else {
        _times[index] = picked;
      }
      _times = ({..._times}.toList()..sort());
    });
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    if (_times.isEmpty) {
      setState(() => _error = l10n.interErrTimes);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final draft = CommitDraft(mode: _mode, days: _days, times: _times, note: _note.text);
    final notifier = ref.read(commitmentsProvider.notifier);
    try {
      if (widget.existing == null) {
        await notifier.commit(widget.subject.id, draft);
      } else {
        await notifier.change(widget.existing!.id, draft);
      }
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
    final edit = widget.existing != null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(edit ? l10n.interCommitEditTitle : l10n.interCommitTitle, style: AppText.title2),
            const SizedBox(height: 14),
            Segmented<CommitMode>(
              value: _mode,
              segments: {CommitMode.once: l10n.interModeOnce, CommitMode.daily: l10n.interModeDaily},
              onChanged: (m) => setState(() => _mode = m),
            ),
            if (_mode == CommitMode.daily) ...[
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: Text(l10n.interDaysLabel, style: AppText.subheadlineEmphasized)),
                CupertinoButton(
                  key: const ValueKey('days-minus'),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: _days > 1 ? () => setState(() => _days--) : null,
                  child: const Icon(CupertinoIcons.minus_circle, size: 26),
                ),
                SizedBox(width: 80, child: Text(l10n.interDaysValue(_days), key: const ValueKey('days-value'), textAlign: TextAlign.center, style: AppText.body.tabular)),
                CupertinoButton(
                  key: const ValueKey('days-plus'),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 44),
                  onPressed: _days < commitDaysMax ? () => setState(() => _days++) : null,
                  child: const Icon(CupertinoIcons.plus_circle, size: 26),
                ),
              ]),
            ],
            const SizedBox(height: 14),
            Text(l10n.interTimesLabel, style: AppText.subheadlineEmphasized),
            const SizedBox(height: 2),
            Text(l10n.interTimesHint, style: AppText.footnote.tint(c.secondaryLabel)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < _times.length; i++)
                Container(
                  key: ValueKey('time-${_times[i]}'),
                  decoration: ShapeDecoration(color: c.accentSoft, shape: const StadiumBorder()),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    CupertinoButton(
                      padding: const EdgeInsets.only(left: 14, right: 4),
                      minimumSize: const Size(0, 36),
                      onPressed: () => _pick(i),
                      child: Text(_times[i], style: AppText.subheadlineEmphasized.tint(c.accentText).tabular),
                    ),
                    if (_times.length > 1)
                      Semantics(
                        label: l10n.interRemoveTime(_times[i]),
                        button: true,
                        child: CupertinoButton(
                          padding: const EdgeInsets.only(left: 2, right: 10),
                          minimumSize: const Size(0, 36),
                          onPressed: () => setState(() => _times.removeAt(i)),
                          child: Icon(CupertinoIcons.xmark_circle_fill, size: 18, color: c.accentText),
                        ),
                      )
                    else
                      const SizedBox(width: 10),
                  ]),
                ),
              if (_times.length < commitTimesMax)
                CupertinoButton(
                  key: const ValueKey('add-time'),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(0, 36),
                  color: c.tertiaryBackground,
                  borderRadius: BorderRadius.circular(999),
                  onPressed: () => _pick(null),
                  child: Text(l10n.interAddTime, style: AppText.subheadlineEmphasized.tint(c.accentText)),
                ),
            ]),
            const SizedBox(height: 16),
            Text(l10n.interNoteLabel, style: AppText.subheadlineEmphasized),
            const SizedBox(height: 8),
            PrayerTextField(key: const ValueKey('commit-note'), controller: _note, placeholder: l10n.interNoteHint, maxLength: commitNoteMax, minLines: 2),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(liveRegion: true, child: Text(_error!, key: const ValueKey('commit-error'), style: AppText.footnote.tint(c.label))),
              ),
            PrimaryButton(key: const ValueKey('commit-confirm'), label: edit ? l10n.interCommitSave : l10n.interCommitConfirm, loading: _sending, onPressed: _submit),
          ]),
        ),
      ),
    );
  }
}
