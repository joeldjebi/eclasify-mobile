import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final follows = ref.watch(followsProvider);
    final settings = ref.watch(settingsProvider);
    final top = MediaQuery.paddingOf(context).top;
    final firstFollow = follows.firstOrNull;

    return ListView(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16),
      children: [
        Container(
          height: 190 + top,
          padding: EdgeInsets.fromLTRB(16, top + 24, 16, 6),
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5A4216), AppColors.bg]),
          ),
          alignment: Alignment.bottomLeft,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Container(
              width: 96,
              height: 96,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.gold,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 8))],
              ),
              child: Text(
                (me?.firstName ?? me?.displayName ?? 'E').characters.first.toUpperCase(),
                style: const TextStyle(color: AppColors.bg, fontSize: 40, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('PROFIL', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xFFE8D6B0))),
                Text(me == null ? 'Bienvenue' : (me.firstName == null ? 'Mon compte' : me.displayName),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                Text(
                  me == null
                      ? 'Écoute sans compte'
                      : '${me.phone ?? me.email ?? ''} · ${follows.length} église${follows.length > 1 ? 's' : ''} suivie${follows.length > 1 ? 's' : ''}',
                  style: const TextStyle(fontSize: 13, color: Color(0xFFB3B3B3)),
                ),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (me == null)
              GoldButton(label: 'Se connecter avec mon numéro', onPressed: () => context.push('/login'))
            else
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
                onPressed: () => context.push('/profile-edit'),
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: AppColors.outline)),
                  child: const Text('Modifier le profil', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.text)),
                ),
              ),
            const SizedBox(height: 18),
            if (firstFollow != null)
              GestureDetector(
                onTap: () => context.openOrg(firstFollow.slug),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10)),
                  child: Row(children: [
                    OrgAvatar(seed: firstFollow.id, name: firstFollow.name, imageUrl: firstFollow.logoUrl),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Mon église', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        Text(firstFollow.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.headline),
                      ]),
                    ),
                    const Icon(CupertinoIcons.chevron_right, size: 18, color: AppColors.textSecondary),
                  ]),
                ),
              ),
            const SizedBox(height: 18),
            const Text('Réglages', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            for (final (key, label, hint) in [
              ('wifiOnly', 'Télécharger en Wi-Fi uniquement', 'Préserve vos données mobiles'),
              ('notifications', 'Nouvelles publications', 'Notification quand vos églises publient'),
              ('autoDownload', 'Télécharger les nouveautés', 'Les derniers messages de vos églises, hors ligne'),
            ])
              SizedBox(
                height: 56,
                child: Row(children: [
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                      Text(hint, style: AppText.caption.copyWith(fontSize: 12.5)),
                    ]),
                  ),
                  CupertinoSwitch(
                    value: settings[key] ?? false,
                    activeTrackColor: AppColors.gold,
                    onChanged: (_) => ref.read(settingsProvider.notifier).toggle(key),
                  ),
                ]),
              ),
            const SizedBox(height: 8),
            _Link(label: 'Mes semences', value: 'Historique et reçus', onTap: () => context.push('/profile/seeds')),
            _Link(label: 'Langue', value: 'Français', onTap: () {}),
            _Link(label: 'Aide et contact', value: '', onTap: () => context.push('/login-help')),
            if (me != null)
              CupertinoButton(
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
                onPressed: () => showCupertinoDialog<void>(
                  context: context,
                  builder: (d) => CupertinoAlertDialog(
                    title: const Text('Se déconnecter ?'),
                    content: const Text('Vos téléchargements restent sur ce téléphone.'),
                    actions: [
                      CupertinoDialogAction(onPressed: () => Navigator.pop(d), child: const Text('Annuler')),
                      CupertinoDialogAction(
                        isDestructiveAction: true,
                        onPressed: () {
                          Navigator.pop(d);
                          ref.read(authProvider.notifier).logout();
                        },
                        child: const Text('Se déconnecter'),
                      ),
                    ],
                  ),
                ),
                child: const Text('Se déconnecter', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.danger)),
              ),
          ]),
        ),
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.value, required this.onTap});
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
            Text(value, style: AppText.subhead),
          ]),
        ),
      );
}
