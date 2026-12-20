import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/api/friendly_errors.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_models.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/prayer_widgets.dart' show PrayerListSkeleton;
import 'servant_form.dart';
import 'servant_widgets.dart';

enum _Step { question, type, form, declaration }

/// « Devenir serviteur de Dieu » : vérifie l'éligibilité (église → renvoi vers pro.eclesify.com,
/// profil déjà là → son espace), puis le parcours : question « église ? », type, page publique,
/// déclaration sur l'honneur, envoi, puis identité.
class ServantApplyScreen extends ConsumerStatefulWidget {
  const ServantApplyScreen({super.key});

  @override
  ConsumerState<ServantApplyScreen> createState() => _ServantApplyScreenState();
}

class _ServantApplyScreenState extends ConsumerState<ServantApplyScreen> {
  final _form = ServantFormController();
  _Step _step = _Step.question;
  bool _hasChurch = false;
  ServantType? _type;
  bool _declared = false;
  bool _sending = false;
  bool _redirected = false;
  String? _error;

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  void _go(_Step s) => setState(() {
        _step = s;
        _error = null;
      });

  void _back() => switch (_step) {
        _Step.question => context.canPop() ? context.pop() : context.go('/home'),
        _Step.type => _go(_Step.question),
        _Step.form => _go(_Step.type),
        _Step.declaration => _go(_Step.form),
      };

  /// Profil déjà là : son espace (validé, suspendu) ou le suivi de la demande.
  void _toExisting(ServantStatus? status) {
    if (_redirected) return;
    _redirected = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (status?.hasSpace == true) {
        context.go('/space');
      } else {
        context.pushReplacement('/servant-status');
      }
    });
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    if (!_declared) {
      setState(() => _error = l10n.servantErrDecl);
      return;
    }
    final type = _type;
    if (type == null) {
      _go(_Step.type);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final router = GoRouter.of(context);
    try {
      final p = await ref.read(servantProfileProvider.notifier).apply(_form.draft(type.id));
      if (!mounted) return;
      showBanner(
          context,
          !p.identity.canSkip
              ? l10n.servantApplied
              : (p.identity.fromIntercessor ? l10n.servantKycFromIntercessor : l10n.servantKycAlreadyVerified),
          kind: BannerKind.success);
      if (p.identity.canSkip) {
        router.pushReplacement('/servant-status');
      } else {
        router.pushReplacement('/servant-kyc?apply=1');
      }
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.status == 409) {
        // Une demande existe déjà : on la recharge et on mène au suivi
        await ref.read(servantProfileProvider.notifier).reload();
        if (mounted) router.pushReplacement('/servant-status');
        return;
      }
      if (e is ApiException && e.status == 403) ref.invalidate(servantEligibilityProvider);
      setState(() {
        _sending = false;
        _error = friendlyMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final me = ref.watch(meProvider);
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: Text(l10n.servantApplyTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
        const SizedBox(height: 4),
        Text(l10n.servantApplyLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
      ]),
    );

    Widget body;
    if (me == null) {
      body = PinnedScrollBody(storageKey: 'servant-guest', slivers: [
        SliverToBoxAdapter(
          child: EmptyState(icon: CupertinoIcons.lock_fill, title: l10n.prayerMineGuestTitle, action: l10n.prayerSignIn, onAction: () => context.push('/login')),
        ),
      ]);
    } else {
      final elig = ref.watch(servantEligibilityProvider);
      final e = elig.value;
      if (e == null) {
        body = PinnedScrollBody(storageKey: 'servant-gate', slivers: [
          SliverToBoxAdapter(
            child: elig.hasError
                ? ErrorView(error: elig.error!, onRetry: () => ref.invalidate(servantEligibilityProvider))
                : const PrayerListSkeleton(count: 2),
          ),
        ]);
      } else if (e.hasProfile) {
        _toExisting(e.status);
        body = const PinnedScrollBody(storageKey: 'servant-existing', slivers: [SliverToBoxAdapter(child: PrayerListSkeleton(count: 1))]);
      } else if (e.church != null) {
        body = PinnedScrollBody(storageKey: 'servant-church', slivers: [
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ServantChurchNotice(churchName: e.church!.name))),
        ]);
      } else {
        body = PinnedScrollBody(storageKey: 'servant-step-${_step.name}', slivers: [
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _stepView(context))),
        ]);
      }
    }
    return FixedHeaderPage(header: header, body: body);
  }

  Widget _stepView(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final n = _Step.values.indexOf(_step) + 1;
    Widget title(String t, [String? lead]) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.servantStepOf(n, _Step.values.length), key: const ValueKey('servant-step'), style: AppText.caption1.tint(c.secondaryLabel)),
          const SizedBox(height: 4),
          Semantics(header: true, child: Text(t, style: AppText.title2)),
          if (lead != null) ...[const SizedBox(height: 6), Text(lead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4))],
        ]);
    Widget backButton() => Center(
          child: CupertinoButton(
            key: const ValueKey('servant-back'),
            onPressed: _sending ? null : _back,
            child: Text(l10n.servantBack, style: AppText.subheadlineEmphasized.tint(c.secondaryLabel)),
          ),
        );

    switch (_step) {
      case _Step.question:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          title(l10n.servantQuestionTitle, l10n.servantQuestionHint),
          const SizedBox(height: 16),
          if (_hasChurch) ...[
            const ServantChurchNotice(),
            const SizedBox(height: 10),
            Center(
              child: CupertinoButton(
                key: const ValueKey('servant-church-undo'),
                onPressed: () => setState(() => _hasChurch = false),
                child: Text(l10n.servantBack, style: AppText.subheadlineEmphasized.tint(c.secondaryLabel)),
              ),
            ),
          ] else ...[
            PrimaryButton(key: const ValueKey('servant-no-church'), label: l10n.servantQuestionNo, onPressed: () => _go(_Step.type)),
            const SizedBox(height: 10),
            SecondaryButton(key: const ValueKey('servant-has-church'), label: l10n.servantQuestionYes, onPressed: () => setState(() => _hasChurch = true)),
          ],
        ]);
      case _Step.type:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          title(l10n.servantTypeTitle, l10n.servantTypeLead),
          const SizedBox(height: 14),
          ServantTypePicker(
            selectedId: _type?.id,
            onSelect: (t) {
              setState(() => _type = t);
              _go(_Step.form);
            },
          ),
          backButton(),
        ]);
      case _Step.form:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          title(l10n.servantFormTitle, l10n.servantFormLead),
          if (_type != null) ...[
            const SizedBox(height: 10),
            Align(alignment: AlignmentDirectional.centerStart, child: ServantTypeBadge(type: _type!)),
          ],
          ServantFormFields(form: _form),
          const SizedBox(height: 16),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(liveRegion: true, child: Text(_error!, key: const ValueKey('servant-error'), style: AppText.footnote.tint(c.label).copyWith(height: 1.35))),
            ),
          PrimaryButton(
            key: const ValueKey('servant-continue'),
            label: l10n.commonContinue,
            onPressed: () {
              final problem = _form.validate(context);
              if (problem != null) {
                setState(() => _error = problem);
              } else {
                _go(_Step.declaration);
              }
            },
          ),
          backButton(),
        ]);
      case _Step.declaration:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          title(l10n.servantDeclTitle, l10n.servantDeclLead),
          const SizedBox(height: 16),
          Semantics(
            checked: _declared,
            child: GestureDetector(
              key: const ValueKey('servant-declaration'),
              behavior: HitTestBehavior.opaque,
              onTap: _sending ? null : () => setState(() {
                    _declared = !_declared;
                    _error = null;
                  }),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(_declared ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle, size: 26, color: _declared ? c.accent : c.tertiaryLabel),
                  const SizedBox(width: 12),
                  Expanded(child: Text(l10n.servantDeclCheck, style: AppText.body.copyWith(height: 1.4))),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(l10n.servantDeclNote, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
          const SizedBox(height: 16),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(liveRegion: true, child: Text(_error!, key: const ValueKey('servant-error'), style: AppText.footnote.tint(c.label).copyWith(height: 1.35))),
            ),
          PrimaryButton(key: const ValueKey('servant-submit'), label: l10n.servantSubmit, loading: _sending, onPressed: _submit),
          backButton(),
        ]);
    }
  }
}
