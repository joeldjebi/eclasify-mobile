import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_controller.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});
  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final _first = TextEditingController(text: ref.read(meProvider)?.firstName ?? '');
  late final _last = TextEditingController(text: ref.read(meProvider)?.lastName ?? '');
  late final _email = TextEditingController(text: ref.read(meProvider)?.email ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(authProvider.notifier).updateProfile(
            firstName: _first.text.trim().isEmpty ? null : _first.text.trim(),
            lastName: _last.text.trim().isEmpty ? null : _last.text.trim(),
            email: _email.text.trim().isEmpty ? null : _email.text.trim(),
          );
      if (mounted) {
        showToast(context, 'Profil enregistré.');
        context.pop();
      }
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          children: [
            SizedBox(
              height: 52,
              child: Row(children: [
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  onPressed: () => context.pop(),
                  child: const Text('Annuler', style: TextStyle(color: AppColors.sand)),
                ),
                const Expanded(child: Text('Modifier le profil', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const CupertinoActivityIndicator()
                      : const Text('Enregistrer', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            Center(
              child: Container(
                width: 112,
                height: 112,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle),
                child: Text((me?.firstName ?? 'E').characters.first.toUpperCase(),
                    style: const TextStyle(color: AppColors.bg, fontSize: 46, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: _Field(label: 'Prénom', controller: _first, hints: const [AutofillHints.givenName])),
                  const SizedBox(width: 10),
                  Expanded(child: _Field(label: 'Nom', controller: _last, hints: const [AutofillHints.familyName])),
                ]),
                const SizedBox(height: 16),
                _Field(label: 'E-mail de secours (facultatif)', controller: _email, keyboard: TextInputType.emailAddress, hints: const [AutofillHints.email], placeholder: 'awa@exemple.com'),
                const SizedBox(height: 6),
                const Text('Si vous perdez votre numéro, il permet de récupérer votre compte et vos téléchargements.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.45)),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
                  child: Column(children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => context.push('/phone-change'),
                      child: Container(
                        height: 58,
                        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFF2E2E2E)))),
                        child: Row(children: [
                          Expanded(
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const Text('Numéro de téléphone', style: AppText.subhead),
                              Text(me?.phone ?? 'Aucun', style: AppText.headline),
                            ]),
                          ),
                          const Text('Changer', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.gold)),
                        ]),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => context.push('/delete-account'),
                      child: const SizedBox(
                        height: 50,
                        width: double.infinity,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Supprimer mon compte', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.danger)),
                        ),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.controller, this.keyboard, this.hints, this.placeholder});
  final String label;
  final TextEditingController controller;
  final TextInputType? keyboard;
  final List<String>? hints;
  final String? placeholder;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
        const SizedBox(height: 6),
        CupertinoTextField(
          controller: controller,
          keyboardType: keyboard,
          autofillHints: hints,
          placeholder: placeholder,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          style: const TextStyle(color: AppColors.text, fontSize: 16, fontWeight: FontWeight.w500),
          placeholderStyle: const TextStyle(color: AppColors.textMuted, fontSize: 16),
          decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(10)),
        ),
      ]);
}
