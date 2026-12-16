import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/i18n.dart';
import '../../core/push/push_reminder.dart';
import '../../ui/motion.dart';
import '../../ui/tokens.dart';

/// Carte discrète de l'accueil : invite à activer les notifications (revient tous les 3 jours
/// tant qu'elles ne sont pas autorisées). Invisible sinon.
class PushReminderSection extends ConsumerWidget {
  const PushReminderSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(pushReminderProvider);
    return AnimatedSize(
      duration: AppMotion.fade(context, AppMotion.normal),
      curve: AppMotion.enter,
      alignment: Alignment.topCenter,
      child: visible
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: PushReminderCard(
                onEnable: () =>
                    ref.read(pushReminderProvider.notifier).enable(),
                onLater: () => ref.read(pushReminderProvider.notifier).later(),
              ),
            )
          : const SizedBox(width: double.infinity),
    );
  }
}

class PushReminderCard extends StatelessWidget {
  const PushReminderCard({
    super.key,
    required this.onEnable,
    required this.onLater,
  });
  final VoidCallback onEnable;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Container(
      key: const ValueKey('push-reminder'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: ShapeDecoration(
        color: c.accentSoft,
        shape: AppRadius.shape(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: ShapeDecoration(
                  color: c.accent,
                  shape: AppRadius.shape(AppRadius.md),
                ),
                child: Icon(
                  CupertinoIcons.bell_fill,
                  color: c.onAccent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    l10n.pushReminderBody,
                    style: AppText.subheadline
                        .tint(c.label)
                        .copyWith(height: 1.35),
                  ),
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: CupertinoButton(
                key: const ValueKey('push-reminder-later'),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(44, 44),
                onPressed: onLater,
                child: Text(
                  l10n.sheetLater,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.subheadlineEmphasized.tint(c.secondaryLabel),
                )),
              ),
              Flexible(
                child: CupertinoButton(
                key: const ValueKey('push-reminder-enable'),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(44, 44),
                onPressed: onEnable,
                child: Text(
                  l10n.pushReminderEnable,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.subheadlineEmphasized.tint(c.accentText),
                )),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
