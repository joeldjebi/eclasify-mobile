import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/lives/live_alerts.dart';
import '../../core/player/downloads.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/brand.dart';
import '../../ui/page.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'avatar.dart';

/// Profil (ouvert depuis l'avatar de l'accueil) : compte, église, apparence, téléchargements,
/// notifications, semences, aide.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final me = ref.watch(meProvider);
    final follows = ref.watch(followsProvider);
    final settings = ref.watch(settingsProvider);
    final mode = ref.watch(themeModeProvider);
    final firstFollow = follows.firstOrNull;
    final downloadsBytes = ref.watch(downloadsProvider).values.fold<int>(0, (a, d) => a + d.sizeBytes);

    Widget toggle(String key) => CupertinoSwitch(
          value: settings[key] ?? false,
          activeTrackColor: c.accent,
          onChanged: (_) => ref.read(settingsProvider.notifier).toggle(key),
        );

    return LargeTitlePage(
      title: 'Profil',
      previousPageTitle: 'Accueil',
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
            child: Row(children: [
              const MyAvatar(size: 72, editable: true),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(me == null ? 'Bienvenue' : me.displayName,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title2.copyWith(fontWeight: FontWeight.w700)),
                  Text(
                    me == null
                        ? 'Écoute sans compte'
                        : '${me.phone ?? me.email ?? ''} · ${follows.length} église${follows.length > 1 ? 's' : ''} suivie${follows.length > 1 ? 's' : ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.footnote.tint(c.secondaryLabel).tabular,
                  ),
                ]),
              ),
            ]),
          ),
        ),
        SliverSection(
          child: me == null
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: PrimaryButton(label: 'Se connecter avec mon numéro', onPressed: () => context.push('/login')),
                )
              : InsetGroup(children: [
                  InsetRow(icon: CupertinoIcons.person_crop_circle, title: 'Modifier le profil', onTap: () => context.push('/profile-edit')),
                  if (firstFollow != null)
                    InsetRow(
                      leading: OrgAvatar(seed: firstFollow.id, name: firstFollow.name, acronym: firstFollow.acronym, imageUrl: firstFollow.logoUrl, size: 29),
                      title: 'Mon église',
                      value: firstFollow.shortName,
                      onTap: () => context.openOrg(firstFollow.slug),
                    ),
                ]),
        ),
        SliverSection(
          child: InsetGroup(
            header: 'Apparence',
            footer: 'Automatique suit le réglage du téléphone (clair le jour, sombre le soir si activé).',
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: Segmented<ThemeMode>(
                    value: mode,
                    segments: {for (final m in [ThemeMode.system, ThemeMode.light, ThemeMode.dark]) m: themeModeLabel(m)},
                    onChanged: (m) => ref.read(themeModeProvider.notifier).set(m),
                  ),
                ),
              ),
            ],
          ),
        ),
        SliverSection(
          child: InsetGroup(
            header: 'Téléchargements',
            footer: downloadsBytes > 0 ? '${formatBytes(downloadsBytes)} utilisés sur ce téléphone.' : 'La taille de chaque message s’affiche avant le téléchargement.',
            children: [
              InsetRow(
                icon: CupertinoIcons.wifi,
                iconColor: AppColors.sky,
                title: 'Wi-Fi uniquement',
                subtitle: 'Préserve vos données mobiles',
                trailing: toggle('wifiOnly'),
              ),
              InsetRow(
                icon: CupertinoIcons.arrow_down_circle_fill,
                iconColor: AppColors.green,
                title: 'Télécharger les nouveautés',
                subtitle: 'Les derniers messages de vos églises',
                trailing: toggle('autoDownload'),
              ),
            ],
          ),
        ),
        SliverSection(
          child: InsetGroup(
            header: 'Notifications',
            footer: 'Rappel 10 min avant les directs prévus. Sur iPhone, l’annonce « en direct » arrive quand Eclesify est ouverte ou vient d’être quittée.',
            children: [
              InsetRow(
                icon: CupertinoIcons.bell_fill,
                iconColor: AppColors.pink,
                title: 'Directs et nouveautés',
                subtitle: 'Quand vos églises passent en direct',
                trailing: CupertinoSwitch(
                  key: const ValueKey('notifications-switch'),
                  value: settings['notifications'] ?? false,
                  activeTrackColor: c.accent,
                  onChanged: (on) {
                    ref.read(settingsProvider.notifier).toggle('notifications');
                    // Activé à la main : bon moment pour demander l'autorisation du téléphone
                    if (on) ref.read(liveAlertsProvider).requestPermission(explicit: true);
                  },
                ),
              ),
            ],
          ),
        ),
        SliverSection(
          child: InsetGroup(children: [
            InsetRow(
                icon: CupertinoIcons.leaf_arrow_circlepath, title: 'Mes semences', value: 'Reçus', onTap: () => context.push('/home/profile/seeds')),
            InsetRow(icon: CupertinoIcons.globe, iconColor: AppColors.indigo, title: 'Langue', value: 'Français', chevron: false),
            InsetRow(
                icon: CupertinoIcons.question_circle_fill,
                iconColor: AppColors.slate,
                title: 'Aide et contact',
                onTap: () => context.push('/login-help')),
          ]),
        ),
        SliverSection(
          child: InsetGroup(
            header: 'À propos',
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
                child: Column(children: [
                  const BrandLogo.vertical(width: 96),
                  const SizedBox(height: 12),
                  Text('Écoutez la Parole, où que vous soyez.',
                      textAlign: TextAlign.center, style: AppText.footnote.tint(c.secondaryLabel)),
                ]),
              ),
            ],
          ),
        ),
        if (me != null)
          SliverSection(
            child: InsetGroup(children: [
              InsetRow(
                title: 'Se déconnecter',
                destructive: true,
                chevron: false,
                onTap: () => showCupertinoDialog<void>(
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
              ),
            ]),
          ),
      ],
    );
  }
}
