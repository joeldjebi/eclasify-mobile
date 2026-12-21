import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/i18n/i18n.dart';
import '../../core/push/companion_notifications.dart';
import '../../core/push/companion_rules.dart';
import '../../core/storage/local_store.dart';
import '../../ui/page.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

/// Suggestions envoyées par le serveur, type par type (GET / PUT /me/push { companion }).
/// null tant qu'elles ne sont pas connues (hors connexion : les interrupteurs restent grisés).
class CompanionServerPrefsNotifier extends Notifier<Map<String, bool>?> {
  @override
  Map<String, bool>? build() {
    final me = ref.watch(meProvider);
    if (me != null) Future.microtask(_load);
    return null;
  }

  static Map<String, bool>? _parse(Object? res) {
    if (res is! Map || res['companion'] is! Map) return null;
    final m = res['companion'] as Map;
    return {for (final t in companionServerTypes) t: m[t] != false};
  }

  Future<void> _load() async {
    try {
      final res = await ref.read(apiProvider).get<Map<String, dynamic>>('/me/push');
      if (ref.mounted) state = _parse(res);
    } catch (_) {}
  }

  Future<void> set(String type, bool on) async {
    final before = state;
    if (before == null) return;
    state = {...before, type: on};
    try {
      final res = await ref.read(apiProvider).put<dynamic>('/me/push', {
        'companion': {type: on},
      });
      if (ref.mounted) state = _parse(res) ?? state;
    } catch (_) {
      if (ref.mounted) state = before;
    }
  }
}

final companionServerPrefsProvider = NotifierProvider<CompanionServerPrefsNotifier, Map<String, bool>?>(CompanionServerPrefsNotifier.new);

/// Profil → Notifications → Suggestions : un interrupteur par type de suggestion.
class SuggestionsScreen extends ConsumerWidget {
  const SuggestionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final enabled = ref.watch(settingsProvider)['notifications'] ?? true;
    final muted = ref.watch(companionMutedProvider);
    final me = ref.watch(meProvider);
    final server = ref.watch(companionServerPrefsProvider);

    Widget toggle(Key key, bool value, ValueChanged<bool>? onChanged) =>
        CupertinoSwitch(key: key, value: value, activeTrackColor: c.accent, onChanged: enabled ? onChanged : null);

    InsetRow local(CompanionLocalType type, IconData icon, Color color, String title, String subtitle) => InsetRow(
      icon: icon,
      iconColor: color,
      title: title,
      subtitle: subtitle,
      trailing: toggle(
        Key('suggestions.${type.name}'),
        !muted.contains(type),
        (on) => ref.read(companionMutedProvider.notifier).set(type, on),
      ),
    );

    InsetRow remote(String type, IconData icon, Color color, String title, String subtitle) => InsetRow(
      icon: icon,
      iconColor: color,
      title: title,
      subtitle: subtitle,
      trailing: toggle(
        Key('suggestions.$type'),
        server?[type] ?? false,
        server == null ? null : (on) => ref.read(companionServerPrefsProvider.notifier).set(type, on),
      ),
    );

    return LargeTitlePage(
      title: l10n.profileSuggestions,
      previousPageTitle: l10n.profileTitle,
      slivers: [
        SliverSection(
          child: InsetGroup(
            header: l10n.companionSettingsPhone,
            footer: enabled ? l10n.companionSettingsPhoneFooter : l10n.companionSettingsOffFooter,
            children: [
              local(
                CompanionLocalType.resume,
                CupertinoIcons.play_circle_fill,
                AppColors.blue,
                l10n.companionResume,
                l10n.companionResumeSubtitle,
              ),
              local(
                CompanionLocalType.needs,
                CupertinoIcons.heart_circle_fill,
                AppColors.teal,
                l10n.companionNeeds,
                l10n.companionNeedsSubtitle,
              ),
            ],
          ),
        ),
        SliverSection(
          child: InsetGroup(
            header: l10n.companionSettingsAccount,
            footer: me == null ? l10n.companionSettingsLoginFooter : l10n.companionSettingsAccountFooter,
            children: [
              remote('popular', CupertinoIcons.flame_fill, AppColors.indigo, l10n.companionPopular, l10n.companionPopularSubtitle),
              remote(
                'testimony',
                CupertinoIcons.quote_bubble_fill,
                AppColors.green,
                l10n.companionTestimony,
                l10n.companionTestimonySubtitle,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
