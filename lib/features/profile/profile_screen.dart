import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../home/prayer_section.dart' show prayerHighlightsProvider;
import '../../core/servants/servant_models.dart' show ServantStatus;
import '../../core/servants/servant_state.dart';
import '../prayer/testify_flow.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/push/push_service.dart';
import '../../core/player/downloads.dart';
import '../../core/player/hls_playback.dart';
import '../../core/player/playback_options.dart';
import '../../core/storage/local_store.dart';
import '../../router.dart';
import '../../ui/adaptive_blur.dart';
import '../../ui/brand.dart';
import '../../ui/page.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import 'avatar.dart';
import 'language_sheet.dart';

/// Profil (ouvert depuis l'avatar de l'accueil) : compte, mon espace (semences, prières),
/// notifications, lecture et données, préférences, aide, à propos.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final me = ref.watch(meProvider);
    final language = ref.watch(languagePrefProvider);
    final follows = ref.watch(followsProvider);
    final settings = ref.watch(settingsProvider);
    final mode = ref.watch(themeModeProvider);
    final firstFollow = follows.firstOrNull;
    final playback = ref.watch(playbackOptionsProvider);
    final notifGranted = ref.watch(pushPermissionProvider);
    final servantStatus = me == null ? null : ref.watch(servantProfileProvider.select(servantStatusOf));
    final downloadsBytes = ref.watch(downloadsProvider).values.fold<int>(0, (a, d) => a + d.sizeBytes);

    Widget toggle(String key) => CupertinoSwitch(
          value: settings[key] ?? false,
          activeTrackColor: c.accent,
          onChanged: (_) => ref.read(settingsProvider.notifier).toggle(key),
        );

    return LargeTitlePage(
      title: l10n.profileTitle,
      previousPageTitle: l10n.profileBackHome,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
            child: Row(children: [
              const MyAvatar(size: 72, editable: true),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(me == null ? l10n.profileWelcome : me.displayName,
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title2.copyWith(fontWeight: FontWeight.w700)),
                  Text(
                    me == null
                        ? l10n.profileListeningWithoutAccount
                        : '${me.phone ?? me.email ?? ''} · ${l10n.profileFollowedChurches(follows.length)}',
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
                  child: PrimaryButton(label: l10n.profileSignInWithNumber, onPressed: () => context.push('/login')),
                )
              : InsetGroup(children: [
                  InsetRow(icon: CupertinoIcons.person_crop_circle, title: l10n.profileEdit, onTap: () => context.push('/profile-edit')),
                  if (firstFollow != null)
                    InsetRow(
                      leading: OrgAvatar(seed: firstFollow.id, name: firstFollow.name, acronym: firstFollow.acronym, imageUrl: firstFollow.logoUrl, size: 29),
                      title: l10n.profileMyChurch,
                      value: firstFollow.shortName,
                      onTap: () => context.openOrg(firstFollow.slug),
                    ),
                ]),
        ),
        // Mon espace : ce que le fidèle consulte le plus, juste sous son compte
        SliverSection(
          child: InsetGroup(header: l10n.profileMySpace, children: [
            InsetRow(
                icon: donateIcon, title: l10n.profileMySeeds, value: l10n.profileReceipts, onTap: () => context.push('/home/profile/seeds')),
            InsetRow(
              key: const Key('profile.orders'),
              icon: CupertinoIcons.bag_fill,
              iconColor: AppColors.orangeMoney,
              title: l10n.profileMyPurchases,
              value: l10n.profileMyPurchasesValue,
              onTap: () => context.push('/home/profile/orders'),
            ),
            if (me != null)
              InsetRow(
                key: const Key('profile.prayers'),
                icon: CupertinoIcons.hand_raised_fill,
                iconColor: AppColors.violet,
                title: l10n.prayerProfileMine,
                onTap: () => context.push('/prayers'),
              ),
            if (me != null)
              InsetRow(
                key: const Key('profile.testify'),
                icon: CupertinoIcons.checkmark_seal_fill,
                iconColor: AppColors.green,
                title: l10n.prayerTestifyProfile,
                onTap: () async {
                  if (await startTestimony(context, ref)) ref.invalidate(prayerHighlightsProvider);
                },
              ),
            if (me != null)
              InsetRow(
                key: const Key('profile.offerings'),
                icon: CupertinoIcons.gift_fill,
                iconColor: AppColors.pink,
                title: l10n.profileMyOfferings,
                onTap: () => context.push('/offerings'),
              ),
            if (me != null)
              InsetRow(
                key: const Key('profile.intercessor'),
                icon: CupertinoIcons.person_2_fill,
                iconColor: AppColors.indigo,
                title: l10n.interSpaceLink,
                onTap: () => context.push('/intercession'),
              ),
            // Serviteur de Dieu : devenir serviteur, suivre ma demande, ou ouvrir mon espace
            if (me != null)
              InsetRow(
                key: const Key('profile.servant'),
                icon: CupertinoIcons.book_fill,
                iconColor: AppColors.orangeMoney,
                title: switch (servantStatus) {
                  null => l10n.servantProfileBecome,
                  ServantStatus.verified || ServantStatus.suspended => l10n.servantProfileSpace,
                  _ => l10n.servantProfileStatus,
                },
                onTap: () => context.push('/servant'),
              ),
            InsetRow(
              key: const Key('profile.prayerWall'),
              icon: CupertinoIcons.square_grid_2x2_fill,
              iconColor: AppColors.teal,
              title: l10n.prayerProfileWall,
              onTap: () => context.push('/prayer-wall'),
            ),
          ]),
        ),
        SliverSection(
          child: InsetGroup(
            header: l10n.profileNotifications,
            footer: notifGranted == false ? l10n.profileNotificationsOffFooter : l10n.profileLiveReminderFooter,
            children: [
              // État réel : autorisation du téléphone (touché : la demande, ou les réglages du téléphone)
              InsetRow(
                key: const Key('profile.notificationsPhone'),
                icon: notifGranted == false ? CupertinoIcons.bell_slash_fill : CupertinoIcons.bell_fill,
                iconColor: notifGranted == false ? AppColors.slate : AppColors.green,
                title: l10n.profileNotificationsPhone,
                value: notifGranted == null ? null : (notifGranted ? l10n.profileNotificationsOn : l10n.profileNotificationsOff),
                onTap: notifGranted == null
                    ? null
                    : () => notifGranted ? ref.read(pushBackendProvider).openSettings() : ref.read(pushProvider).enableFromSettings(),
              ),
              InsetRow(
                icon: CupertinoIcons.dot_radiowaves_left_right,
                iconColor: AppColors.pink,
                title: l10n.profileLiveAlerts,
                subtitle: l10n.profileLiveAlertsSubtitle,
                trailing: CupertinoSwitch(
                  key: const ValueKey('notifications-switch'),
                  value: settings['notifications'] ?? false,
                  activeTrackColor: c.accent,
                  onChanged: (on) {
                    ref.read(settingsProvider.notifier).toggle('notifications');
                    // Activé à la main : bon moment pour demander l'autorisation du téléphone
                    if (on) ref.read(pushProvider).enableFromSettings();
                  },
                ),
              ),
              InsetRow(
                key: const Key('profile.suggestions'),
                icon: CupertinoIcons.sparkles,
                iconColor: AppColors.indigo,
                title: l10n.profileSuggestions,
                subtitle: l10n.profileSuggestionsSubtitle,
                onTap: () => context.push('/home/profile/suggestions'),
              ),
            ],
          ),
        ),
        // Lecture et téléchargements réunis : tout ce qui touche aux données mobiles
        SliverSection(
          child: InsetGroup(
            header: l10n.profilePlaybackData,
            footer: [
              switch (playback.dataMode) {
                DataMode.auto => l10n.profileDataAutoFooter,
                DataMode.saver => l10n.profileDataEcoFooter,
                DataMode.max => l10n.profileDataMaxFooter,
              },
              if (downloadsBytes > 0) l10n.profileDownloadsUsed(formatBytes(downloadsBytes)),
            ].join(' '),
            children: [
              InsetRow(
                icon: CupertinoIcons.antenna_radiowaves_left_right,
                iconColor: AppColors.teal,
                title: l10n.profileDataSaver,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: Segmented<DataMode>(
                    key: const Key('profile.dataMode'),
                    value: playback.dataMode,
                    segments: {
                      DataMode.auto: l10n.profileDataAuto,
                      DataMode.saver: l10n.profileDataEco,
                      DataMode.max: l10n.profileDataMax,
                    },
                    onChanged: (m) => ref.read(playbackOptionsProvider.notifier).setDataMode(m),
                  ),
                ),
              ),
              InsetRow(
                icon: CupertinoIcons.headphones,
                iconColor: AppColors.indigo,
                title: l10n.profileVideoAudioMobile,
                subtitle: l10n.profileVideoAudioMobileSubtitle,
                trailing: CupertinoSwitch(
                  key: const Key('profile.videoAudioMobile'),
                  value: playback.videoAudioOnMobile,
                  activeTrackColor: c.accent,
                  onChanged: (on) => ref.read(playbackOptionsProvider.notifier).setVideoAudioOnMobile(on),
                ),
              ),
              InsetRow(
                icon: CupertinoIcons.wifi,
                iconColor: AppColors.sky,
                title: l10n.profileWifiOnly,
                subtitle: l10n.profileWifiOnlySubtitle,
                trailing: toggle('wifiOnly'),
              ),
              InsetRow(
                icon: CupertinoIcons.arrow_down_circle_fill,
                iconColor: AppColors.green,
                title: l10n.profileAutoDownload,
                subtitle: l10n.profileAutoDownloadSubtitle,
                trailing: toggle('autoDownload'),
              ),
            ],
          ),
        ),
        SliverSection(
          child: InsetGroup(
            header: l10n.profilePreferences,
            children: [
              InsetRow(
                icon: CupertinoIcons.circle_lefthalf_fill,
                iconColor: AppColors.slate,
                title: l10n.profileAppearance,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: Segmented<ThemeMode>(
                    value: mode,
                    segments: {for (final m in [ThemeMode.system, ThemeMode.light, ThemeMode.dark]) m: _themeModeLabel(l10n, m)},
                    onChanged: (m) => ref.read(themeModeProvider.notifier).set(m),
                  ),
                ),
              ),
              InsetRow(
                key: const Key('profile.language'),
                icon: CupertinoIcons.globe,
                iconColor: AppColors.indigo,
                title: l10n.languageTitle,
                value: languagePrefLabel(l10n, language),
                onTap: () => showLanguageSheet(context),
              ),
              InsetRow(
                  icon: CupertinoIcons.question_circle_fill,
                  iconColor: AppColors.slate,
                  title: l10n.profileHelp,
                  onTap: () => context.push('/login-help')),
            ],
          ),
        ),
        SliverSection(
          child: InsetGroup(
            header: l10n.profileAbout,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
                child: Column(children: [
                  // Réglage caché « Mode léger » : un appui long sur le logo change le flou (auto, léger, complet)
                  GestureDetector(
                    key: const Key('profile.blurMode'),
                    behavior: HitTestBehavior.opaque,
                    onLongPress: () {
                      final next = BlurMode.values[(BlurPolicy.mode.value.index + 1) % BlurMode.values.length];
                      BlurPolicy.mode.value = next;
                      ref.read(prefsProvider).setString(BlurPolicy.prefsKey, next.name);
                      showToast(
                          context,
                          switch (next) {
                            BlurMode.auto => l10n.profileBlurAuto,
                            BlurMode.light => l10n.profileBlurLight,
                            BlurMode.full => l10n.profileBlurFull,
                          });
                    },
                    child: const BrandLogo.vertical(width: 72),
                  ),
                  const SizedBox(height: 12),
                  Text(l10n.loginTagline,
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
                title: l10n.profileSignOut,
                destructive: true,
                chevron: false,
                onTap: () => showCupertinoDialog<void>(
                  context: context,
                  builder: (d) => CupertinoAlertDialog(
                    title: Text(l10n.profileSignOutConfirmTitle),
                    content: Text(l10n.profileSignOutConfirmBody),
                    actions: [
                      CupertinoDialogAction(onPressed: () => Navigator.pop(d), child: Text(l10n.commonCancel)),
                      CupertinoDialogAction(
                        isDestructiveAction: true,
                        onPressed: () {
                          Navigator.pop(d);
                          ref.read(authProvider.notifier).logout();
                        },
                        child: Text(l10n.profileSignOut),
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

/// Libellé d'une apparence (Automatique, Clair, Sombre).
String _themeModeLabel(AppLocalizations l10n, ThemeMode m) => switch (m) {
      ThemeMode.system => l10n.profileAppearanceAutomatic,
      ThemeMode.light => l10n.profileAppearanceLight,
      ThemeMode.dark => l10n.profileAppearanceDark,
    };
