import '../common/select_fields.dart';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/friendly_errors.dart';
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_repository.dart';
import '../../core/servants/servant_state.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/offering_screens.dart' show pickSelfieProvider, kycSelfieMaxBytes;
import 'servant_widgets.dart';

/// Identité du serviteur : nom, pièce, numéro et selfie (caméra seulement), comme les intercesseurs.
/// [fromApply] : on arrive de la demande ; après l'envoi, le suivi s'ouvre. Sinon, retour à l'écran d'origine.
class ServantKycScreen extends ConsumerStatefulWidget {
  const ServantKycScreen({super.key, this.fromApply = false});
  final bool fromApply;

  @override
  ConsumerState<ServantKycScreen> createState() => _ServantKycScreenState();
}

class _ServantKycScreenState extends ConsumerState<ServantKycScreen> {
  final _name = TextEditingController();
  final _type = TextEditingController();
  final _number = TextEditingController();
  String? _selfie;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _type.dispose();
    _number.dispose();
    super.dispose();
  }

  Future<void> _take() async {
    final l10n = context.l10n;
    final path = await ref.read(pickSelfieProvider)();
    if (path == null || !mounted) return;
    var tooBig = false;
    try {
      tooBig = File(path).lengthSync() > kycSelfieMaxBytes;
    } catch (_) {}
    setState(() {
      _selfie = tooBig ? null : path;
      _error = tooBig ? l10n.kycErrSelfieSize : null;
    });
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    final name = _name.text.trim();
    final number = _number.text.trim();
    String? problem;
    if (name.length < 3 || name.length > 120) {
      problem = l10n.kycErrName;
    } else if (number.length < 4 || number.length > 40) {
      problem = l10n.kycErrNumber;
    } else if (_selfie == null) {
      problem = l10n.kycErrSelfie;
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final router = GoRouter.of(context);
    try {
      await ref.read(servantRepositoryProvider).submitKyc(fullName: name, idType: _type.text, idNumber: number, selfiePath: _selfie!);
      await ref.read(servantProfileProvider.notifier).reload();
      if (!mounted) return;
      showToast(context, l10n.kycSent);
      if (widget.fromApply) {
        router.pushReplacement('/servant-status');
      } else {
        router.pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = friendlyMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(l10n.servantKycTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle)),
          const SizedBox(height: 4),
          Text(l10n.servantKycLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
        ]),
      ),
      body: PinnedScrollBody(storageKey: 'servant-kyc', slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ServantFieldLabel(l10n.kycFullName),
              servantField(context, _name, l10n.kycFullNameHint, key: const ValueKey('servant-kyc-name'), maxLength: 120),
              ServantFieldLabel(l10n.kycIdType),
              IdTypeField(fieldKey: const ValueKey('servant-kyc-type'), controller: _type),
              ServantFieldLabel(l10n.kycIdNumber),
              servantField(context, _number, l10n.kycIdNumberHint, key: const ValueKey('servant-kyc-number'), maxLength: 40),
              ServantFieldLabel(l10n.kycSelfie),
              Text(l10n.kycSelfieHint, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
              const SizedBox(height: 10),
              if (_selfie != null)
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: Image.file(File(_selfie!),
                        key: const ValueKey('servant-kyc-preview'),
                        width: 180,
                        height: 180,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(width: 180, height: 180, color: c.fill)),
                  ),
                ),
              SecondaryButton(
                key: const ValueKey('servant-kyc-take'),
                label: _selfie == null ? l10n.kycTakeSelfie : l10n.kycRetake,
                icon: CupertinoIcons.camera_fill,
                onPressed: _busy ? null : _take,
              ),
              const SizedBox(height: 16),
              Text(l10n.kycPrivacy, style: AppText.caption1.tint(c.secondaryLabel).copyWith(height: 1.4)),
              const SizedBox(height: 14),
              if (_error != null)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_error!, key: const ValueKey('servant-kyc-error'), style: AppText.footnote.tint(c.label))),
              PrimaryButton(key: const ValueKey('servant-kyc-submit'), label: l10n.kycSubmit, loading: _busy, onPressed: _submit),
              if (widget.fromApply)
                Center(
                  child: CupertinoButton(
                    key: const ValueKey('servant-kyc-later'),
                    onPressed: _busy ? null : () => GoRouter.of(context).pushReplacement('/servant-status'),
                    child: Text(l10n.servantKycLater, style: AppText.subheadlineEmphasized.tint(c.secondaryLabel)),
                  ),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}
