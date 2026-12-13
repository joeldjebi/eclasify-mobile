import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_controller.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'avatar.dart';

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
    final uploading = ref.watch(avatarUploadProvider) != null;
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              // Grande taille de texte : les boutons se partagent la largeur, le titre cède en premier.
              child: Row(children: [
                Flexible(
                  flex: 2,
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    onPressed: () => context.pop(),
                    child: Text('Annuler', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body.tint(context.colors.secondaryLabel)),
                  ),
                ),
                const Expanded(
                    flex: 3,
                    child: Text('Modifier le profil',
                        textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.headline)),
                Flexible(
                  flex: 2,
                  child: CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const CupertinoActivityIndicator()
                        : Text('Enregistrer', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.headline.tint(context.colors.accentText)),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            const Center(child: MyAvatar(size: 112, editable: true)),
            Center(
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minimumSize: const Size(0, 44),
                onPressed: uploading ? null : () => showAvatarActions(context, ref),
                child: Text(
                  uploading ? 'Envoi de la photo…' : (me?.avatarUrl == null ? 'Ajouter une photo' : 'Modifier la photo'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.subheadlineEmphasized.tint(context.colors.accentText),
                ),
              ),
            ),
            const SizedBox(height: 10),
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
                Text('Si vous perdez votre numéro, il permet de récupérer votre compte et vos téléchargements.',
                    style: AppText.caption1.tint(context.colors.tertiaryLabel).copyWith(height: 1.45)),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(12)),
                  child: Column(children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => context.push('/phone-change'),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 58),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.colors.separator))),
                        child: Row(children: [
                          Expanded(
                            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('Numéro de téléphone', style: AppText.footnote.tint(context.colors.secondaryLabel)),
                              Text(me?.phone ?? 'Aucun', style: AppText.subheadlineEmphasized.tabular),
                            ]),
                          ),
                          Text('Changer', style: AppText.subheadlineEmphasized.tint(context.colors.accentText)),
                        ]),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => context.push('/delete-account'),
                      child: SizedBox(
                        height: 50,
                        width: double.infinity,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Supprimer mon compte', style: AppText.subheadlineEmphasized.tint(context.colors.danger)),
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
        Text(label, style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
        const SizedBox(height: 6),
        CupertinoTextField(
          controller: controller,
          keyboardType: keyboard,
          autofillHints: hints,
          placeholder: placeholder,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          style: AppText.calloutEmphasized,
          placeholderStyle: AppText.callout.tint(context.colors.tertiaryLabel),
          decoration: BoxDecoration(color: context.colors.fill, borderRadius: BorderRadius.circular(10)),
        ),
      ]);
}
