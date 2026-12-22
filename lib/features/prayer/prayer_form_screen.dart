import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/api/friendly_errors.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/prayer/prayer_models.dart';
import '../../core/prayer/prayer_repository.dart';
import '../../core/prayer/prayer_state.dart';
import '../../ui/haptics.dart';
import '../../ui/skeleton.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../../ui/async_fade.dart';
import 'prayer_widgets.dart';

/// À qui adresser la demande.
enum PrayerDest { church, intercessors, both }

/// Demander la prière : un seul écran (feuille plein écran), sobre et rassurant. Le texte saisi
/// n'est ni enregistré sur le téléphone ni journalisé ; il n'est envoyé qu'à l'église choisie.
/// Après l'envoi : un écran de confirmation (avec un message d'aide si `distress`).
class PrayerFormScreen extends ConsumerStatefulWidget {
  const PrayerFormScreen({super.key, this.initialOrgId});

  /// Église présélectionnée (ex : depuis sa page), si le fidèle la suit.
  final String? initialOrgId;

  @override
  ConsumerState<PrayerFormScreen> createState() => _PrayerFormScreenState();
}

class _PrayerFormScreenState extends ConsumerState<PrayerFormScreen> {
  final _text = TextEditingController();
  final _wallText = TextEditingController();
  String? _churchId;
  PrayerDest _dest = PrayerDest.church;
  bool _consent = false;
  DateTime? _blockedUntil;
  String? _needSlug;
  PrayerVisibility _visibility = PrayerVisibility.pastorOnly;
  bool _anonymous = false;
  bool _contactMe = false;
  PrayerChannel _channel = PrayerChannel.call;
  bool _shareOnWall = false;
  bool _wallEdited = false;
  bool _wallAnonymous = false;
  bool _sending = false;
  String? _error;
  ({PrayerSubmitResult result, String? church})? _sent;

  @override
  void initState() {
    super.initState();
    _text.addListener(_syncWallText);
  }

  @override
  void dispose() {
    _text.dispose();
    _wallText.dispose();
    super.dispose();
  }

  /// Version publique : reprend le texte (280 caractères au plus) tant qu'elle n'est pas modifiée.
  void _syncWallText() {
    if (!_shareOnWall || _wallEdited) return;
    _wallText.text = _shorten(_text.text.trim());
  }

  static String _shorten(String t) {
    if (t.length <= prayerWallMax) return t;
    var cut = t.substring(0, prayerWallMax - 1);
    // Ne coupe pas un emoji en deux
    if (cut.codeUnitAt(cut.length - 1) >= 0xD800 && cut.codeUnitAt(cut.length - 1) <= 0xDBFF) cut = cut.substring(0, cut.length - 1);
    return '${cut.trimRight()}…';
  }

  bool get _toChurch => _dest != PrayerDest.intercessors;
  bool get _toIntercessors => _dest != PrayerDest.church;

  bool get _effectiveWallAnonymous => _anonymous || _wallAnonymous;

  String? _validate(List<PrayerChurch> churches) {
    final l10n = context.l10n;
    if (_toChurch && (_churchId == null || !churches.any((c) => c.id == _churchId))) return l10n.prayerErrChurchRequired;
    if (_text.text.trim().length < prayerTextMin) return l10n.prayerErrTextRequired;
    if (_toIntercessors && !_consent) return l10n.prayerErrConsent;
    if (_shareOnWall && _wallText.text.trim().isEmpty) return l10n.prayerErrWallRequired;
    return null;
  }

  Future<void> _submit(List<PrayerChurch> churches) async {
    if (_sending) return;
    final problem = _validate(churches);
    if (problem != null) {
      setState(() => _error = problem);
      Haptics.light();
      return;
    }
    final church = _toChurch ? churches.firstWhere((c) => c.id == _churchId) : null;
    final toChurch = _toChurch;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final result = await ref.read(prayerRepositoryProvider).submit(PrayerDraft(
            organizationId: church?.id,
            needSlug: _needSlug,
            text: _text.text,
            visibility: _visibility,
            anonymous: _anonymous,
            contactMe: toChurch && _contactMe && !_anonymous,
            contactChannel: _channel,
            shareOnWall: _shareOnWall,
            wallText: _wallText.text,
            wallAnonymous: _effectiveWallAnonymous,
            toIntercessors: _toIntercessors,
            intercessorConsent: _toIntercessors && _consent,
          ));
      if (!mounted) return;
      // Le texte n'a plus de raison de rester en mémoire
      _text.clear();
      _wallText.clear();
      if (ref.exists(myPrayersProvider)) ref.read(myPrayersProvider.notifier).refresh();
      Haptics.medium();
      setState(() {
        _sending = false;
        _sent = (result: result, church: church?.name);
      });
    } catch (e) {
      if (!mounted) return;
      final limited = e is ApiException && e.status == 429;
      // Sanction après une suppression : le formulaire se désactive avec la date
      final blocked = e is ApiException && e.status == 403 && e.body?['errorCode'] == 'PRAYER_BLOCKED'
          ? DateTime.tryParse('${e.body?['blockedUntil'] ?? ''}')?.toLocal()
          : null;
      setState(() {
        if (blocked != null) _blockedUntil = blocked;
        _sending = false;
        _error = limited ? context.l10n.prayerErrDailyLimit : friendlyMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final me = ref.watch(meProvider);
    final top = MediaQuery.paddingOf(context).top;
    final sent = _sent;
    return Scaffold(
      backgroundColor: c.background,
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, top + 10, 12, 6),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Row(children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(sent != null ? l10n.prayerSentTitle : l10n.prayerTitle,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title2.copyWith(fontWeight: FontWeight.w700)),
                ),
              ),
              RoundIconButton(
                icon: CupertinoIcons.xmark,
                label: l10n.commonClose,
                size: 34,
                iconSize: 16,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ]),
          ),
        ),
        Expanded(
          child: sent != null
              ? _SentView(sent: sent)
              : me == null
                  ? const _GuestView()
                  : _FormBody(state: this),
        ),
      ]),
    );
  }
}

/// Invité : invitation à se connecter.
class _GuestView extends StatelessWidget {
  const _GuestView();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return FillScrollView(
      padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.paddingOf(context).bottom + 20),
      children: [
        const Spacer(),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
            child: Icon(CupertinoIcons.lock_fill, size: 32, color: c.accentText),
          ),
        ),
        const SizedBox(height: 20),
        Text(l10n.prayerSignInTitle, textAlign: TextAlign.center, style: AppText.title2),
        const SizedBox(height: 8),
        Text(l10n.prayerSignInText, textAlign: TextAlign.center, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.5)),
        const Spacer(),
        PrimaryButton(label: l10n.prayerSignIn, onPressed: () => context.push('/login')),
      ],
    );
  }
}

/// Confirmation chaleureuse après l'envoi.
class _SentView extends StatelessWidget {
  const _SentView({required this.sent});
  final ({PrayerSubmitResult result, String? church}) sent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final result = sent.result;
    return FillScrollView(
      key: const ValueKey('prayer-sent'),
      padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.paddingOf(context).bottom + 20),
      children: [
        Center(
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
            child: Icon(CupertinoIcons.heart_fill, size: 36, color: c.accentText),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Text(
            sent.church == null
                ? l10n.prayerSentTextInter
                : (result.toIntercessors ? l10n.prayerSentTextBoth(sent.church!) : l10n.prayerSentText(sent.church!)),
            key: const ValueKey('sent-text'),
            textAlign: TextAlign.center, style: AppText.body.copyWith(height: 1.45)),
        if (result.wallPostId != null) ...[
          const SizedBox(height: 10),
          Text(
              result.wallPublished
                  ? l10n.prayerSentWallPublished
                  : (sent.church == null ? l10n.prayerSentWallPendingInter : l10n.prayerSentWallPending),
              key: ValueKey(result.wallPublished ? 'sent-wall-published' : 'sent-wall-pending'),
              textAlign: TextAlign.center,
              style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45)),
        ],
        if (result.distress) ...[
          const SizedBox(height: 20),
          DistressHelpCard(lines: result.helpLines),
        ],
        const Spacer(),
        const SizedBox(height: 24),
        PrimaryButton(label: l10n.prayerSentDone, onPressed: () => Navigator.of(context).maybePop()),
        const SizedBox(height: 8),
        SecondaryButton(
          label: l10n.prayerSentMine,
          onPressed: () {
            final router = GoRouter.of(context);
            Navigator.of(context).maybePop();
            router.push('/prayers');
          },
        ),
      ],
    );
  }
}

/// Étiquette d'une zone du formulaire.
class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 22),
        child: Semantics(header: true, child: Text(text, style: AppText.subheadlineEmphasized)),
      );
}

class _FormBody extends ConsumerWidget {
  const _FormBody({required this.state});
  final _PrayerFormScreenState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final churches = ref.watch(prayerChurchesProvider);
    return churches.whenFade(
      loading: () => const _FormSkeleton(),
      error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(prayerChurchesProvider)),
      data: (list) => _Form(state: state, churches: list),
    );
  }
}

class _FormSkeleton extends StatelessWidget {
  const _FormSkeleton();

  @override
  Widget build(BuildContext context) => Skeleton(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SkeletonText(style: AppText.callout, lines: 2),
            const SizedBox(height: 16),
            const SkeletonBox(height: 64, radius: AppRadius.lg),
            const SizedBox(height: 24),
            SkeletonText(style: AppText.subheadlineEmphasized, widthFactor: 0.4),
            const SizedBox(height: 8),
            const SkeletonBox(height: 120, radius: AppRadius.md),
            const SizedBox(height: 24),
            const SkeletonBox(height: 140, radius: AppRadius.md),
          ]),
        ),
      );
}

/// Aucune église suivie : la demande ira aux intercesseurs ; on propose de trouver une église.
class _NoChurchNote extends StatelessWidget {
  const _NoChurchNote();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Container(
      key: const ValueKey('no-church-note'),
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.prayerNoChurchInter, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
        CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 44),
          onPressed: () {
            final router = GoRouter.of(context);
            Navigator.of(context).maybePop();
            router.go('/explore');
          },
          child: Text(l10n.prayerFindChurch, style: AppText.subheadlineEmphasized.tint(c.accentText)),
        ),
      ]),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.state, required this.churches});
  final _PrayerFormScreenState state;
  final List<PrayerChurch> churches;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  _PrayerFormScreenState get s => widget.state;

  @override
  void initState() {
    super.initState();
    // Église par défaut : celle de la page d'où l'on vient, sinon la première
    final ids = widget.churches.map((c) => c.id);
    // Sans église suivie : seuls les intercesseurs peuvent recevoir la demande
    if (widget.churches.isEmpty) s._dest = PrayerDest.intercessors;
    s._churchId ??= ids.contains(s.widget.initialOrgId) ? s.widget.initialOrgId : widget.churches.firstOrNull?.id;
  }

  void _set(VoidCallback f) {
    s.setState(f);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final needs = ref.watch(prayerNeedsProvider).value ?? const <PrayerNeed>[];
    final toChurch = s._toChurch;
    final blockedUntil = s._blockedUntil ?? ref.watch(prayerBlockedUntilProvider).value;
    final blockedText = blockedUntil == null ? null : l10n.prayerBlockedUntil(prayerFullDate(context, blockedUntil));
    final who = s._visibility == PrayerVisibility.prayerTeam ? l10n.prayerWhoTeam : l10n.prayerWhoPastor;
    final anonymous = s._anonymous;
    final contactOn = s._contactMe && !anonymous;
    final bottom = MediaQuery.paddingOf(context).bottom;

    Widget choice({required String title, String? subtitle, Widget? leading, required bool selected, required VoidCallback? onTap}) => Semantics(
          selected: selected,
          inMutuallyExclusiveGroup: true,
          child: InsetRow(
            leading: leading,
            title: title,
            subtitle: subtitle,
            chevron: false,
            trailing: selected ? Icon(CupertinoIcons.checkmark_alt, size: 20, color: c.accentText) : const SizedBox(width: 20),
            onTap: onTap == null
                ? null
                : () {
                    Haptics.selection();
                    onTap();
                  },
          ),
        );

    Widget toggle({required String title, String? subtitle, required bool value, required ValueChanged<bool>? onChanged, Key? key}) => InsetRow(
          title: title,
          subtitle: subtitle,
          trailing: CupertinoSwitch(key: key, value: value, activeTrackColor: c.accent, onChanged: onChanged),
        );

    return Column(children: [
      Expanded(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(switch (s._dest) { PrayerDest.church => l10n.prayerFormLead, PrayerDest.intercessors => l10n.prayerFormLeadInter, PrayerDest.both => l10n.prayerFormLeadBoth },
                  key: const ValueKey('prayer-lead'), style: AppText.callout.tint(c.secondaryLabel).copyWith(height: 1.45)),
            ),
            const SizedBox(height: 14),
            // Phrase de confiance, avec un cadenas
            Container(
              key: const ValueKey('prayer-trust'),
              padding: const EdgeInsets.all(14),
              decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.md)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 1), child: Icon(CupertinoIcons.lock_fill, size: 18, color: c.accentText)),
                const SizedBox(width: 10),
                Expanded(child: Text(switch (s._dest) { PrayerDest.church => l10n.prayerFormTrust(who), PrayerDest.intercessors => l10n.prayerFormTrustInter, PrayerDest.both => l10n.prayerFormTrustBoth(who) }, style: AppText.subheadline.copyWith(height: 1.4))),
              ]),
            ),
            _Label(l10n.prayerDestTitle),
            if (widget.churches.isEmpty)
              const _NoChurchNote()
            else
              InsetGroup(margin: EdgeInsets.zero, children: [
                choice(
                  title: l10n.prayerDestChurch,
                  subtitle: l10n.prayerDestChurchHint,
                  selected: s._dest == PrayerDest.church,
                  onTap: () => _set(() => s._dest = PrayerDest.church),
                ),
                choice(
                  title: l10n.prayerDestInter,
                  subtitle: l10n.prayerDestInterHint,
                  selected: s._dest == PrayerDest.intercessors,
                  onTap: () => _set(() {
                    s._dest = PrayerDest.intercessors;
                    s._contactMe = false;
                  }),
                ),
                choice(
                  title: l10n.prayerDestBoth,
                  subtitle: l10n.prayerDestBothHint,
                  selected: s._dest == PrayerDest.both,
                  onTap: () => _set(() => s._dest = PrayerDest.both),
                ),
              ]),
            if (toChurch) ...[
            _Label(l10n.prayerChurch),
            InsetGroup(margin: EdgeInsets.zero, children: [
              for (final church in widget.churches)
                choice(
                  leading: OrgAvatar(seed: church.id, name: church.name, size: 29),
                  title: church.name,
                  selected: s._churchId == church.id,
                  onTap: widget.churches.length == 1 ? null : () => _set(() => s._churchId = church.id),
                ),
            ]),
            ],
            _Label(l10n.prayerSubject),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final n in needs)
                IntrinsicWidth(child: FilterPill(label: n.label, selected: s._needSlug == n.slug, onTap: () => _set(() => s._needSlug = s._needSlug == n.slug ? null : n.slug))),
              IntrinsicWidth(child: FilterPill(key: const ValueKey('need-other'), label: l10n.prayerOther, selected: s._needSlug == null, onTap: () => _set(() => s._needSlug = null))),
            ]),
            _Label(l10n.prayerText),
            PrayerTextField(
              key: const ValueKey('prayer-text'),
              controller: s._text,
              placeholder: l10n.prayerTextPlaceholder,
              maxLength: prayerTextMax,
              minLines: 5,
            ),
            if (s._toIntercessors) ...[
              const SizedBox(height: 14),
              Semantics(
                checked: s._consent,
                child: Pressable(
                  key: const ValueKey('consent-intercessors'),
                  onTap: () {
                    Haptics.selection();
                    _set(() => s._consent = !s._consent);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.md)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(s._consent ? CupertinoIcons.checkmark_square_fill : CupertinoIcons.square,
                          key: ValueKey('consent-${s._consent}'), size: 24, color: s._consent ? c.accent : c.secondaryLabel),
                      const SizedBox(width: 12),
                      Expanded(child: Text(l10n.prayerConsent, style: AppText.subheadline.copyWith(height: 1.4))),
                    ]),
                  ),
                ),
              ),
            ],
            if (toChurch) ...[
            _Label(l10n.prayerVisibility),
            InsetGroup(margin: EdgeInsets.zero, children: [
              choice(
                title: l10n.prayerPastorOnly,
                subtitle: l10n.prayerPastorOnlyHint,
                selected: s._visibility == PrayerVisibility.pastorOnly,
                onTap: () => _set(() => s._visibility = PrayerVisibility.pastorOnly),
              ),
              choice(
                title: l10n.prayerTeam,
                subtitle: l10n.prayerTeamHint,
                selected: s._visibility == PrayerVisibility.prayerTeam,
                onTap: () => _set(() => s._visibility = PrayerVisibility.prayerTeam),
              ),
            ]),
            ],
            const SizedBox(height: AppSpace.xl),
            InsetGroup(margin: EdgeInsets.zero, children: [
              toggle(
                key: const ValueKey('switch-anonymous'),
                title: l10n.prayerAnonymous,
                subtitle: switch (s._dest) { PrayerDest.church => l10n.prayerAnonymousHint, PrayerDest.intercessors => l10n.prayerAnonymousHintInter, PrayerDest.both => l10n.prayerAnonymousHintBoth },
                value: anonymous,
                onChanged: (v) => _set(() {
                  s._anonymous = v;
                  // Anonyme : jamais de recontact
                  if (v) s._contactMe = false;
                }),
              ),
              toggle(
                key: const ValueKey('switch-contact'),
                title: l10n.prayerContactMe,
                subtitle: !toChurch ? l10n.prayerNeedsChurchHint : (anonymous ? l10n.prayerContactMeOff : l10n.prayerContactMeHint),
                value: contactOn && toChurch,
                onChanged: anonymous || !toChurch ? null : (v) => _set(() => s._contactMe = v),
              ),
              if (contactOn && toChurch)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l10n.prayerChannel, style: AppText.footnoteEmphasized.tint(c.secondaryLabel)),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: Segmented<PrayerChannel>(
                        value: s._channel,
                        segments: {PrayerChannel.call: l10n.prayerCall, PrayerChannel.whatsapp: l10n.prayerWhatsapp},
                        onChanged: (v) => _set(() => s._channel = v),
                      ),
                    ),
                  ]),
                ),
              toggle(
                key: const ValueKey('switch-wall'),
                title: l10n.prayerShareOnWall,
                subtitle: toChurch ? l10n.prayerShareOnWallHint : l10n.prayerShareOnWallInterShort,
                value: s._shareOnWall,
                onChanged: (v) => _set(() {
                  s._shareOnWall = v;
                  if (v && !s._wallEdited) s._syncWallText();
                }),
              ),
            ]),
            if (!toChurch)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(l10n.prayerShareOnWallInterHint, key: const ValueKey('wall-inter-note'), style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
              ),
            if (s._shareOnWall) ...[
              _Label(l10n.prayerWallText),
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 4, right: 4),
                child: Text(l10n.prayerWallTextHint(prayerWallMax), style: AppText.footnote.tint(c.secondaryLabel)),
              ),
              PrayerTextField(
                key: const ValueKey('prayer-wall-text'),
                controller: s._wallText,
                placeholder: l10n.prayerWallText,
                maxLength: prayerWallMax,
                minLines: 3,
                onChanged: (_) => s._wallEdited = true,
              ),
              const SizedBox(height: 10),
              InsetGroup(margin: EdgeInsets.zero, children: [
                toggle(
                  key: const ValueKey('switch-wall-anonymous'),
                  title: l10n.prayerWallAnonymous,
                  value: s._effectiveWallAnonymous,
                  onChanged: anonymous ? null : (v) => _set(() => s._wallAnonymous = v),
                ),
              ]),
            ],
          ]),
        ),
      ),
      Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, bottom + 12),
        decoration: BoxDecoration(color: c.background, border: Border(top: BorderSide(color: c.separator, width: 0.5))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (blockedText != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(CupertinoIcons.clock_fill, size: 18, color: c.secondaryLabel),
                const SizedBox(width: 8),
                Expanded(child: Text(blockedText, key: const ValueKey('prayer-blocked'), style: AppText.footnote.tint(c.label).copyWith(height: 1.35))),
              ]),
            )
          else if (s._error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(CupertinoIcons.info_circle_fill, size: 18, color: c.secondaryLabel),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(s._error!, key: const ValueKey('prayer-error'), style: AppText.footnote.tint(c.label).copyWith(height: 1.35)),
                  ),
                ),
              ]),
            ),
          PrimaryButton(
            key: const ValueKey('prayer-submit'),
            label: l10n.prayerSubmit,
            icon: CupertinoIcons.paperplane_fill,
            loading: s._sending,
            onPressed: blockedText != null ? null : () => s._submit(widget.churches),
          ),
        ]),
      ),
    ]);
  }
}

/// Ouvre le formulaire ; un invité est d'abord invité à se connecter (l'écran le fait aussi).
void openPrayerForm(BuildContext context, {String? orgId}) =>
    context.push(orgId == null ? '/prayer/new' : '/prayer/new?org=${Uri.encodeQueryComponent(orgId)}');
