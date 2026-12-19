import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ui/spinner.dart';
import '../../core/api/api_client.dart';
import '../../core/auth/account_models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/config.dart';
import '../../ui/brand.dart';
import '../../ui/code_fields.dart';
import '../../ui/countdown.dart';
import '../../ui/motion.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'code_help_screen.dart';
import '../../core/i18n/i18n.dart';

/// Connexion par numéro + code SMS (pas de mot de passe).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phone = TextEditingController();
  String _country = 'CI';
  CodeSent? _sent;
  String? get _sentTo => _sent?.phone;
  bool _busy = false;
  String? _error;

  /// Conditions d'utilisation et politique de confidentialité acceptées (obligatoire pour recevoir un code).
  bool _accepted = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Nouveau code au même numéro (le délai retryAfterSec repart de zéro).
  Future<void> _resend() => _run(() async {
        final sent = await ref.read(authProvider.notifier).requestCode(_country, phoneDigits(_phone.text));
        setState(() => _sent = sent);
        if (mounted) showBanner(context, context.l10n.loginNewCodeSent(sent.phone), kind: BannerKind.success);
      });

  void _changeNumber() => setState(() {
    _sent = null;
    _error = null;
  });

  Widget _errorLine(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            CupertinoIcons.exclamationmark_circle_fill,
            size: 16,
            color: context.colors.danger,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            _error!,
            style: AppText.footnote
                .tint(context.colors.danger)
                .copyWith(height: 1.35),
          ),
        ),
      ],
    ),
  );

  /// Étape 1 : titre, sous-titre, numéro, bouton.
  Widget _phoneStep(BuildContext context, {required bool compact}) {
    final auth = ref.read(authProvider.notifier);
    final c = context.colors;
    return Column(
      key: const ValueKey('phone'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.l10n.loginTagline,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: AppText.largeTitle,
        ),
        if (!compact) ...[
          const SizedBox(height: 10),
          Text(
            context.l10n.loginIntro,
            style: AppText.subheadline
                .tint(c.secondaryLabel)
                .copyWith(height: 1.45),
          ),
        ],
        SizedBox(height: compact ? 18 : 28),
        Text(
          context.l10n.loginPhoneLabel,
          style: AppText.footnoteEmphasized.tint(c.secondaryLabel),
        ),
        const SizedBox(height: 8),
        PhoneField(
          country: _country,
          onCountry: (v) => setState(() => _country = v),
          controller: _phone,
          hasError: _error != null,
        ),
        if (_error != null) _errorLine(context),
        const SizedBox(height: 14),
        TermsCheckbox(
          accepted: _accepted,
          onChanged: (v) => setState(() => _accepted = v),
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          label: context.l10n.loginGetCode,
          loading: _busy,
          onPressed: !_accepted
              ? null
              : () => _run(() async {
                  final sent = await auth.requestCode(_country, phoneDigits(_phone.text));
                  setState(() => _sent = sent);
                }),
        ),
        Center(
          child: CupertinoButton(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            minimumSize: const Size(0, 44),
            onPressed: () => context.pop(),
            child: Text(
              context.l10n.loginContinueWithoutAccount,
              style: AppText.bodyEmphasized,
            ),
          ),
        ),
      ],
    );
  }

  /// Étape 2 : code reçu par SMS.
  Widget _codeStep(BuildContext context, {required bool compact}) {
    final auth = ref.read(authProvider.notifier);
    final c = context.colors;
    return Column(
      key: const ValueKey('code'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.l10n.loginCodeTitle, style: AppText.largeTitle),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: context.l10n.loginCodeSentTo),
              TextSpan(
                text: _sentTo,
                style: AppText.subheadlineEmphasized.tabular.tint(c.label),
              ),
            ],
          ),
          style: AppText.subheadline
              .tint(c.secondaryLabel)
              .copyWith(height: 1.45),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: CupertinoButton(
            padding: const EdgeInsets.only(top: 6, bottom: 6, right: 16),
            minimumSize: const Size(0, 36),
            onPressed: _busy ? null : _changeNumber,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.pencil, size: 15, color: c.accentText),
                const SizedBox(width: 4),
                Text(
                  context.l10n.loginEditNumber,
                  style: AppText.subheadlineEmphasized.tint(c.accentText),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: compact ? 8 : 20),
        CodeInput(
          key: ValueKey(_sent),
          length: _sent!.codeLength,
          hasError: _error != null,
          onCompleted: (code) => _run(() async {
            final cancelled = await auth.verifyCode(
              _country,
              _phone.text,
              code,
            );
            if (cancelled) {
              showBanner(
                null,
                AppLanguage.l10n.authDeletionCancelledWelcome,
                kind: BannerKind.success,
                duration: const Duration(seconds: 5),
              );
            }
            if (context.mounted) context.pop();
          }),
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Center(child: AppSpinner()),
          ),
        if (_error != null) _errorLine(context),
        SizedBox(height: compact ? 8 : 20),
        Center(
          child: Countdown(
            until: _sent!.resendAt,
            builder: (context, left) => CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
              minimumSize: const Size(0, 44),
              onPressed: left > 0 || _busy ? null : _resend,
              child: Text(
                left > 0
                    ? context.l10n.loginResendIn(formatCountdown(left))
                    : context.l10n.loginResend,
                textAlign: TextAlign.center,
                style: AppText.subheadlineEmphasized
                    .tint(left > 0 ? c.tertiaryLabel : c.accentText)
                    .tabular,
              ),
            ),
          ),
        ),
        Center(
          child: CupertinoButton(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            minimumSize: const Size(0, 44),
            onPressed: () async {
              final result = await context.push<String>(
                '/login-help',
                extra: CodeHelpArgs(phone: _sentTo, resendAt: _sent?.resendAt),
              );
              if (result == codeHelpResend) await _resend();
            },
            child: Text(
              context.l10n.loginCodeNotReceived,
              textAlign: TextAlign.center,
              style: AppText.subheadlineEmphasized.tint(c.secondaryLabel),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mq = MediaQuery.of(context);
    final keyboard = mq.viewInsets.bottom > 0;
    // Petit écran, grand texte ou clavier ouvert : on resserre (sous-titre masqué, logo réduit)
    final compact =
        mq.size.height < 600 || mq.textScaler.scale(10) > 11.5 || keyboard;
    return Scaffold(
      backgroundColor: c.background,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c.accentSoft, c.background],
            stops: const [0, 0.4],
          ),
        ),
        child: SafeArea(
          // Page fixe : ne défile que si le contenu dépasse (clavier ouvert, très grand texte)
          child: CustomScrollView(
            physics: const ClampingScrollPhysics(),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          BrandLogo.horizontal(width: compact ? 100 : 120),
                          const Spacer(),
                          CupertinoButton(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            minimumSize: const Size(44, 44),
                            onPressed: () => context.pop(),
                            child: Text(
                              context.l10n.loginLater,
                              style: AppText.bodyEmphasized.tint(
                                c.secondaryLabel,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Spacer(flex: compact ? 1 : 3),
                      AutofillGroup(
                        onDisposeAction: AutofillContextAction.cancel,
                        child: AnimatedSwitcher(
                          duration: AppMotion.fade(context, AppMotion.normal),
                          switchInCurve: AppMotion.enter,
                          switchOutCurve: AppMotion.exit,
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.topCenter,
                            children: [...previous, ?current],
                          ),
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: AppMotion.reduced(context)
                                    ? child
                                    : SlideTransition(
                                        position: Tween(
                                          begin: const Offset(0.04, 0),
                                          end: Offset.zero,
                                        ).animate(animation),
                                        child: child,
                                      ),
                              ),
                          child: _sentTo == null
                              ? _phoneStep(context, compact: compact)
                              : _codeStep(context, compact: compact),
                        ),
                      ),
                      Spacer(flex: compact ? 1 : 3),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Case à cocher des conditions générales d'utilisation et de la politique de confidentialité :
/// les deux textes ouvrent la page web correspondante.
class TermsCheckbox extends StatefulWidget {
  const TermsCheckbox({
    super.key,
    required this.accepted,
    required this.onChanged,
  });
  final bool accepted;
  final ValueChanged<bool> onChanged;

  @override
  State<TermsCheckbox> createState() => _TermsCheckboxState();
}

class _TermsCheckboxState extends State<TermsCheckbox> {
  final _terms = TapGestureRecognizer();
  final _privacy = TapGestureRecognizer();

  @override
  void initState() {
    super.initState();
    _terms.onTap = () => _open(termsUrl);
    _privacy.onTap = () => _open(privacyUrl);
  }

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  Future<void> _open(Uri url) async {
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final link = AppText.footnoteEmphasized
        .tint(c.accentText)
        .copyWith(
          decoration: TextDecoration.underline,
          decorationColor: c.accentText,
        );
    return Semantics(
      container: true,
      checked: widget.accepted,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            key: const ValueKey('terms-checkbox'),
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onChanged(!widget.accepted),
            child: Padding(
              padding: const EdgeInsets.only(right: 10, top: 2, bottom: 2),
              child: Icon(
                widget.accepted
                    ? CupertinoIcons.checkmark_square_fill
                    : CupertinoIcons.square,
                size: 24,
                color: widget.accepted ? c.accent : c.tertiaryLabel,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text.rich(
                TextSpan(
                  style: AppText.footnote
                      .tint(c.secondaryLabel)
                      .copyWith(height: 1.4),
                  children: [
                    TextSpan(
                      text: l10n.loginTermsAcceptPrefix,
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => widget.onChanged(!widget.accepted),
                    ),
                    TextSpan(
                      text: l10n.loginTermsLink,
                      style: link,
                      recognizer: _terms,
                    ),
                    TextSpan(text: l10n.loginTermsAnd),
                    TextSpan(
                      text: l10n.loginPrivacyLink,
                      style: link,
                      recognizer: _privacy,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
