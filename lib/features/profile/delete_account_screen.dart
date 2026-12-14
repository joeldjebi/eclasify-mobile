import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/account_models.dart';
import '../../core/auth/auth_controller.dart';
import '../../ui/back_scaffold.dart';
import '../../ui/code_fields.dart';
import '../../ui/countdown.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

enum _Step { intro, confirm, done }

/// Suppression du compte (exigée par l'App Store et Google Play), en 3 temps :
/// conséquences et motif → confirmation par code SMS (ou mot de passe) avec le choix
/// « Supprimer dans 30 jours » / « Supprimer immédiatement » → écran final, puis accueil.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});
  @override
  ConsumerState<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  _Step _step = _Step.intro;
  bool _checked = false;
  DeletionReason? _reason;
  DeletionChallenge? _challenge;
  DeletionResult? _result;
  String _code = '';
  final _password = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;
  String? _error;

  /// Refus du serveur (seul administrateur d'un ministère, Super Admin) : affiché en clair.
  String? _blocked;
  List<String> _blockedOrgs = const [];

  AuthController get _auth => ref.read(authProvider.notifier);

  @override
  void dispose() {
    _password.dispose();
    _scroll.dispose();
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
      if (!mounted) return;
      if (e.status == 409) {
        setState(() {
          _blocked = e.message;
          _blockedOrgs = [
            for (final o in (e.body?['organizations'] as List? ?? const [])) (o as Map)['name'] as String,
          ];
        });
        // L'explication s'affiche en haut de la page : on y remonte
        if (_scroll.hasClients) {
          unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut));
        }
      } else if (e.status == 401 || e.status == 400) {
        setState(() => _error = e.message);
      } else {
        showToast(context, e.message, kind: BannerKind.notice);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _request() => _run(() async {
        final challenge = await _auth.requestDeletion();
        setState(() {
          _challenge = challenge;
          _blocked = null;
          _code = '';
          _step = _Step.confirm;
        });
      });

  Future<void> _resend() => _run(() async {
        final challenge = await _auth.requestDeletion();
        setState(() => _challenge = challenge);
        if (mounted) showToast(context, 'Nouveau code envoyé.', kind: BannerKind.success);
      });

  bool get _proofReady =>
      _challenge!.bySms ? _code.length == (_challenge!.code?.codeLength ?? 4) : _password.text.isNotEmpty;

  Future<void> _confirm({required bool immediate}) => _run(() async {
        final result = await _auth.confirmDeletion(
          code: _challenge!.bySms ? _code : null,
          password: _challenge!.bySms ? null : _password.text,
          reason: _reason,
          immediate: immediate,
        );
        setState(() {
          _result = result;
          _step = _Step.done;
        });
      });

  Future<void> _confirmImmediate() async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
        title: const Text('Supprimer immédiatement ?'),
        content: const Text('Votre compte sera effacé tout de suite, sans possibilité de retour.'),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
          CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok == true) await _confirm(immediate: true);
  }

  @override
  Widget build(BuildContext context) => switch (_step) {
        _Step.intro => _intro(context),
        _Step.confirm => _confirmStep(context),
        _Step.done => _done(context),
      };

  // ── 1. Conséquences et motif ──

  Widget _intro(BuildContext context) => BackScaffold(
        // Clé par étape : chaque étape repart du haut de la page
        key: const ValueKey(_Step.intro),
        controller: _scroll,
        title: 'Supprimer mon compte',
        lead: 'Cette action est définitive. Vous pourrez toujours écouter sans compte.',
        bottom: Column(children: [
          PrimaryButton(
            label: 'Supprimer mon compte',
            color: context.colors.danger,
            loading: _busy,
            onPressed: _checked ? _request : null,
          ),
          const SizedBox(height: 8),
          Text('Un code de confirmation vous sera envoyé par SMS.',
              textAlign: TextAlign.center, style: AppText.caption1.tint(context.colors.tertiaryLabel)),
        ]),
        children: [
          if (_blocked != null) ...[_BlockedCard(message: _blocked!, organizations: _blockedOrgs), const SizedBox(height: 18)],
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('SERA SUPPRIMÉ', style: AppText.footnoteEmphasized.tint(context.colors.danger)),
              const SizedBox(height: 6),
              for (final item in const [
                'Votre profil, votre photo et votre numéro',
                'Vos églises et prédicateurs suivis, vos J’aime',
                'Votre historique et vos reprises de lecture',
                'Vos commentaires (remplacés par « Commentaire supprimé »)',
              ])
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 30),
                  child: Row(children: [
                    Container(width: 6, height: 6, decoration: BoxDecoration(color: context.colors.danger, shape: BoxShape.circle)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(item, style: AppText.subheadline)),
                  ]),
                ),
              const SizedBox(height: 12),
              Text('SERA CONSERVÉ', style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
              const SizedBox(height: 6),
              Text('Les reçus de vos semences, sans votre nom ni votre numéro, pour la comptabilité des églises.',
                  style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5)),
            ]),
          ),
          const SizedBox(height: 22),
          Text('Pourquoi partez-vous ? (facultatif)', style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              for (final r in DeletionReason.values)
                Semantics(
                  selected: _reason == r,
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _reason = _reason == r ? null : r),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(children: [
                          Expanded(child: Text(r.label, style: AppText.subheadline)),
                          const SizedBox(width: 10),
                          Icon(
                            _reason == r ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                            size: 22,
                            color: _reason == r ? context.colors.accentText : context.colors.opaqueSeparator,
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 18),
          Semantics(
            checked: _checked,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _checked = !_checked),
              child: Row(children: [
                Icon(_checked ? CupertinoIcons.checkmark_square_fill : CupertinoIcons.square,
                    color: _checked ? context.colors.danger : context.colors.opaqueSeparator, size: 26),
                const SizedBox(width: 12),
                const Expanded(child: Text('Je comprends que la suppression est définitive.', style: AppText.subheadline)),
              ]),
            ),
          ),
        ],
      );

  // ── 2. Confirmation ──

  Widget _confirmStep(BuildContext context) {
    final challenge = _challenge!;
    final sent = challenge.code;
    final days = challenge.graceDays;
    final until = DateFormat('d MMMM y', 'fr_FR').format(DateTime.now().add(Duration(days: days)));
    return BackScaffold(
      key: const ValueKey(_Step.confirm),
      controller: _scroll,
      onBack: _busy ? () {} : () => setState(() => _step = _Step.intro),
      title: 'Confirmez la suppression',
      lead: challenge.bySms
          ? 'Saisissez le code envoyé par SMS au ${sent?.phone ?? 'numéro de votre compte'}.'
          : 'Saisissez le mot de passe de votre compte.',
      bottom: Column(children: [
        PrimaryButton(
          label: 'Supprimer dans $days jours',
          color: context.colors.danger,
          loading: _busy,
          onPressed: _proofReady && !_busy ? () => _confirm(immediate: false) : null,
        ),
        const SizedBox(height: 6),
        CupertinoButton(
          onPressed: _proofReady && !_busy ? _confirmImmediate : null,
          child: Text('Supprimer immédiatement',
              textAlign: TextAlign.center,
              style: AppText.bodyEmphasized.tint(_proofReady ? context.colors.danger : context.colors.tertiaryLabel)),
        ),
      ]),
      children: [
        if (_blocked != null) ...[_BlockedCard(message: _blocked!, organizations: _blockedOrgs), const SizedBox(height: 18)],
        if (challenge.bySms) ...[
          CodeInput(
            key: ValueKey(sent),
            length: sent?.codeLength ?? 4,
            onChanged: (v) => setState(() {
              _code = v;
              _error = null;
            }),
            onCompleted: (v) => setState(() => _code = v),
          ),
          Countdown(
            until: sent?.resendAt,
            builder: (context, left) => CupertinoButton(
              padding: const EdgeInsets.only(top: 8),
              alignment: Alignment.centerLeft,
              onPressed: left > 0 || _busy ? null : _resend,
              child: Text(
                left > 0 ? 'Renvoyer le code dans ${formatCountdown(left)}' : 'Renvoyer le code',
                style: AppText.subheadlineEmphasized.tint(left > 0 ? context.colors.tertiaryLabel : context.colors.accentText).tabular,
              ),
            ),
          ),
        ] else
          CupertinoTextField(
            controller: _password,
            obscureText: true,
            autofocus: true,
            autofillHints: const [AutofillHints.password],
            placeholder: 'Mot de passe',
            onChanged: (_) => setState(() => _error = null),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            style: AppText.calloutEmphasized,
            placeholderStyle: AppText.callout.tint(context.colors.tertiaryLabel),
            decoration: BoxDecoration(
                color: context.colors.fill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.colors.accentText, width: 2)),
          ),
        if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: AppText.footnote.tint(context.colors.accentText))],
        const SizedBox(height: 18),
        _ChoiceInfo(
          icon: CupertinoIcons.clock,
          title: 'Supprimer dans $days jours',
          text: 'Vous êtes déconnecté partout. Changé d’avis ? Reconnectez-vous avant le $until : la suppression sera annulée.',
        ),
        const SizedBox(height: 10),
        _ChoiceInfo(
          icon: CupertinoIcons.trash,
          title: 'Supprimer immédiatement',
          text: 'Votre compte est effacé tout de suite, sans retour possible.',
          danger: true,
        ),
      ],
    );
  }

  // ── 3. Terminé ──

  Widget _done(BuildContext context) {
    final result = _result!;
    final date = result.scheduledAt == null ? null : DateFormat('d MMMM y', 'fr_FR').format(result.scheduledAt!);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: context.colors.background,
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(24, 56, 24, 16), children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(color: context.colors.secondaryBackground, shape: BoxShape.circle),
                    child: Icon(result.deleted ? CupertinoIcons.checkmark : CupertinoIcons.clock, size: 30, color: context.colors.label),
                  ),
                ),
                const SizedBox(height: 24),
                Text(result.deleted ? 'Votre compte a été supprimé' : 'Suppression programmée',
                    maxLines: 3, overflow: TextOverflow.ellipsis, style: AppText.largeTitle.copyWith(height: 1.15)),
                const SizedBox(height: 12),
                Text(
                  result.deleted
                      ? 'Vos données personnelles ont été effacées. Merci d’avoir écouté la Parole avec Eclesify. Vous pouvez continuer à écouter sans compte.'
                      : 'Votre compte sera supprimé le ${date ?? 'dans 30 jours'}. Vous avez été déconnecté de tous vos appareils. Pour annuler, reconnectez-vous simplement avec votre numéro avant cette date.',
                  style: AppText.body.tint(context.colors.secondaryLabel).copyWith(height: 1.5),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: PrimaryButton(label: 'Terminer', onPressed: () => context.go('/welcome')),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Explication d'un des deux choix de suppression.
class _ChoiceInfo extends StatelessWidget {
  const _ChoiceInfo({required this.icon, required this.title, required this.text, this.danger = false});
  final IconData icon;
  final String title;
  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(14)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: danger ? context.colors.danger : context.colors.accentText),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.subheadlineEmphasized),
              const SizedBox(height: 3),
              Text(text, style: AppText.footnote.tint(context.colors.secondaryLabel).copyWith(height: 1.45)),
            ]),
          ),
        ]),
      );
}

/// Refus (message bienveillant) : seul administrateur d'un ministère (liste des ministères à transmettre d'abord).
class _BlockedCard extends StatelessWidget {
  const _BlockedCard({required this.message, required this.organizations});
  final String message;
  final List<String> organizations;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.colors.accentSoft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(CupertinoIcons.info_circle_fill, size: 20, color: context.colors.accentText),
            const SizedBox(width: 8),
            Expanded(child: Text('Une étape avant de supprimer votre compte', style: AppText.subheadlineEmphasized.tint(context.colors.accentText))),
          ]),
          const SizedBox(height: 8),
          Text(
            organizations.isEmpty
                ? message
                : 'Vous êtes le seul administrateur de ${organizations.length > 1 ? 'ces ministères' : 'ce ministère'}. '
                    'Nommez d’abord un autre administrateur depuis le back-office (Équipe), puis réessayez.',
            style: AppText.footnote.tint(context.colors.label).copyWith(height: 1.45),
          ),
          if (organizations.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final name in organizations)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('• $name', style: AppText.footnoteEmphasized.tint(context.colors.label)),
              ),
          ],
        ]),
      );
}
