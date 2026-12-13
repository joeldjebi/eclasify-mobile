import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_controller.dart';
import '../../ui/code_fields.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

/// Connexion par numéro + code SMS (pas de mot de passe).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phone = TextEditingController();
  String _country = 'CI';
  String? _sentTo;
  bool _busy = false;
  String? _error;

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

  @override
  Widget build(BuildContext context) {
    final auth = ref.read(authProvider.notifier);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A2C12), AppColors.bg], stops: [0, 0.45]),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => context.pop(),
                  child: const Text('Plus tard', style: TextStyle(color: AppColors.sand, fontWeight: FontWeight.w500)),
                ),
              ),
              const SizedBox(height: 40),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(16)),
                  child: const Icon(CupertinoIcons.book_fill, color: AppColors.bg, size: 32),
                ),
              ),
              const SizedBox(height: 28),
              const Text('Écoutez la Parole, où que vous soyez.',
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -0.8, height: 1.1)),
              const SizedBox(height: 12),
              const Text('Connectez-vous pour suivre vos églises, télécharger les enseignements et semer.',
                  style: TextStyle(fontSize: 15, color: Color(0xFFB3B3B3), height: 1.5)),
              const SizedBox(height: 36),
              if (_sentTo == null) ...[
                const Text('Numéro de téléphone', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFFB3B3B3))),
                const SizedBox(height: 10),
                PhoneField(country: _country, onCountry: (c) => setState(() => _country = c), controller: _phone),
                if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 13))],
                const SizedBox(height: 20),
                GoldButton(
                  label: 'Recevoir un code',
                  loading: _busy,
                  onPressed: () => _run(() async {
                    final to = await auth.requestCode(_country, _phone.text);
                    setState(() => _sentTo = to);
                  }),
                ),
                Center(
                  child: CupertinoButton(
                    onPressed: () => context.pop(),
                    child: const Text('Continuer sans compte', style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w500)),
                  ),
                ),
              ] else ...[
                Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: 'Code envoyé par SMS au '),
                    TextSpan(text: _sentTo, style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600)),
                  ]),
                  style: const TextStyle(fontSize: 15, color: Color(0xFFB3B3B3)),
                ),
                const SizedBox(height: 14),
                CodeInput(
                  onCompleted: (code) => _run(() async {
                    await auth.verifyCode(_country, _phone.text, code);
                    if (context.mounted) context.pop();
                  }),
                ),
                if (_busy) const Padding(padding: EdgeInsets.only(top: 16), child: CupertinoActivityIndicator()),
                if (_error != null) ...[const SizedBox(height: 10), Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 13))],
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => setState(() {
                      _sentTo = null;
                      _error = null;
                    }),
                    child: const Text('Changer de numéro', style: TextStyle(color: AppColors.text, fontWeight: FontWeight.w500, fontSize: 14)),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => context.push('/login-help', extra: _sentTo),
                    child: const Text('Code non reçu ?', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w500, fontSize: 14)),
                  ),
                ]),
              ],
              const SizedBox(height: 40),
              const Text(
                'En continuant, vous acceptez les conditions d’utilisation et la politique de confidentialité d’Eclesify.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.textMuted, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
