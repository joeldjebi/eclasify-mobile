import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/friendly_errors.dart';
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_models.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/prayer_widgets.dart' show PrayerListSkeleton;
import 'servant_form.dart';
import 'servant_widgets.dart';

/// Modifier mon profil de serviteur, ou corriger une demande refusée. Un changement de nom ou de
/// type remet la page en vérification : un avertissement le dit avant l'enregistrement.
class ServantEditScreen extends ConsumerStatefulWidget {
  const ServantEditScreen({super.key});

  @override
  ConsumerState<ServantEditScreen> createState() => _ServantEditScreenState();
}

class _ServantEditScreenState extends ConsumerState<ServantEditScreen> {
  ServantFormController? _form;
  ServantType? _type;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _form?.dispose();
    super.dispose();
  }

  void _init(ServantProfile p) {
    _form ??= ServantFormController(p);
    _type ??= p.type;
  }

  bool _revalidates(ServantProfile p) => _type!.id != p.type.id || _form!.name.text.trim() != p.displayName;

  Future<void> _save(ServantProfile p) async {
    final l10n = context.l10n;
    final form = _form!;
    final problem = form.validate(context);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    // Profil validé : un changement de nom ou de type masque la page, on demande confirmation
    if (p.verified && _revalidates(p)) {
      final ok = await showCupertinoDialog<bool>(
        context: context,
        builder: (d) => CupertinoAlertDialog(
          title: Text(l10n.servantEditConfirmTitle),
          content: Text(l10n.servantEditConfirmBody),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
            CupertinoDialogAction(key: const ValueKey('servant-confirm-change'), isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(l10n.servantEditConfirmOk)),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final router = GoRouter.of(context);
    try {
      final next = await ref.read(servantProfileProvider.notifier).save(form.draft(_type!.id));
      if (!mounted) return;
      final wasRejected = p.status == ServantStatus.rejected;
      final hidden = !next.status.hasSpace;
      showBanner(
          context,
          wasRejected ? l10n.servantResubmitted : (hidden ? l10n.servantSavedPending : l10n.servantSaved),
          kind: BannerKind.success);
      router.pop();
      // Page masquée (en vérification) : le suivi prend le relais, l'onglet « Mon espace » disparaît
      if (hidden && !wasRejected) router.push('/servant-status');
    } catch (e) {
      if (!mounted) return;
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
    final profile = ref.watch(servantProfileProvider);
    final p = profile.value;
    Widget body;
    if (p == null) {
      body = PinnedScrollBody(storageKey: 'servant-edit-wait', slivers: [
        SliverToBoxAdapter(
          child: profile.hasError
              ? ErrorView(error: profile.error!, onRetry: () => ref.invalidate(servantProfileProvider))
              : const PrayerListSkeleton(count: 2),
        ),
      ]);
    } else {
      _init(p);
      final resubmit = p.status == ServantStatus.rejected;
      body = PinnedScrollBody(storageKey: 'servant-edit', slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (p.verified)
                Container(
                  key: const ValueKey('servant-edit-warning'),
                  padding: const EdgeInsets.all(14),
                  decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.lg)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(CupertinoIcons.info_circle_fill, size: 20, color: c.accentText),
                    const SizedBox(width: 10),
                    Expanded(child: Text(l10n.servantEditWarning, style: AppText.footnote.copyWith(height: 1.4))),
                  ]),
                ),
              ServantFieldLabel(l10n.servantFieldType),
              ServantTypePicker(selectedId: _type!.id, onSelect: (t) => setState(() => _type = t)),
              ServantFormFields(form: _form!),
              const SizedBox(height: 16),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Semantics(liveRegion: true, child: Text(_error!, key: const ValueKey('servant-error'), style: AppText.footnote.tint(c.label).copyWith(height: 1.35))),
                ),
              PrimaryButton(key: const ValueKey('servant-save'), label: resubmit ? l10n.servantResubmit : l10n.commonSave, loading: _sending, onPressed: () => _save(p)),
            ]),
          ),
        ),
      ]);
    }
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Semantics(header: true, child: Text(l10n.servantEditTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
      ),
      body: body,
    );
  }
}
