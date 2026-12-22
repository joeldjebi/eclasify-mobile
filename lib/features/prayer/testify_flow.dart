import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/i18n.dart';
import '../../core/prayer/prayer_models.dart';
import '../../core/prayer/prayer_state.dart';
import '../../ui/haptics.dart';
import '../../ui/spinner.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import 'my_prayers_screen.dart' show destinationLabel;
import 'prayer_form_screen.dart' show openPrayerForm;
import 'prayer_widgets.dart';
import 'testimony_widgets.dart';

/// Demandes dont on peut témoigner : encore ouvertes (marquées exaucées en même temps) ou
/// exaucées sans témoignage. Les closes et celles qui ont déjà un témoignage n'y sont pas.
bool canTestifyAbout(PrayerRequest r) => r.status.isOpen || (r.status == PrayerStatus.answered && r.testimony == null);

/// « Témoigner » (accueil, Profil) : connexion si besoin, choix du sujet, puis la fenêtre de
/// témoignage (texte obligatoire). Le bloc « Prière » de l'accueil est rechargé par l'appelant.
Future<bool> startTestimony(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  if (!await requireLogin(context, ref, reason: l10n.prayerTestifyLoginReason)) return false;
  if (!context.mounted) return false;
  final picked = await showAppSheet<PrayerRequest>(context, const _SubjectSheet());
  if (picked == null || !context.mounted) return false;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final done = await showTestimonySheet(
    context,
    request: picked,
    mode: picked.status.isOpen ? TestimonySheetMode.answer : TestimonySheetMode.create,
    testify: true,
  );
  if (done) showBanner(null, l10n.prayerTestifyThanks, kind: BannerKind.success, overlay: overlay);
  return done;
}

/// Choix du sujet : mes demandes dont je peux témoigner (thème, date, début du texte, statut).
class _SubjectSheet extends ConsumerWidget {
  const _SubjectSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final state = ref.watch(myPrayersProvider);
    final items = state.items.where(canTestifyAbout).toList();

    final Widget body;
    if (state.loading && state.items.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: AppSpinner()),
      );
    } else if (state.error != null && state.items.isEmpty) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.prayerTestifyLoadFailed, style: AppText.subheadline.tint(c.secondaryLabel)),
          const SizedBox(height: 12),
          SecondaryButton(label: l10n.commonRetry, onPressed: () => ref.read(myPrayersProvider.notifier).refresh()),
        ],
      );
    } else if (items.isEmpty && !state.hasMore) {
      body = Column(
        key: const ValueKey('testify-empty'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.prayerTestifyEmptyTitle, style: AppText.headline),
          const SizedBox(height: 6),
          Text(l10n.prayerTestifyEmptyText, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45)),
          const SizedBox(height: 16),
          PrimaryButton(
            key: const ValueKey('testify-ask'),
            label: l10n.prayerHomeEntryAction,
            icon: CupertinoIcons.hand_raised_fill,
            onPressed: () {
              Navigator.of(context).pop();
              openPrayerForm(context);
            },
          ),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final r in items) ...[_SubjectRow(request: r), const SizedBox(height: 8)],
          if (state.hasMore)
            CupertinoButton(
              key: const ValueKey('testify-see-all'),
              padding: const EdgeInsets.symmetric(vertical: 8),
              onPressed: () {
                Navigator.of(context).pop();
                context.push('/prayers');
              },
              child: Text(l10n.prayerTestifySeeAll, style: AppText.subheadlineEmphasized.tint(c.accentText)),
            ),
        ],
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.78),
      child: SingleChildScrollView(
        child: Column(
          key: const ValueKey('testify-sheet'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text(l10n.prayerTestifyPickTitle, style: AppText.title2)),
            const SizedBox(height: 6),
            Text(l10n.prayerTestifyPickLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45)),
            const SizedBox(height: 16),
            body,
          ],
        ),
      ),
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.request});
  final PrayerRequest request;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final r = request;
    final open = r.status.isOpen;
    final date = r.createdAt == null ? null : prayerDate(context, r.createdAt!);
    final title = [?r.need?.label, ?date].join(' · ');
    final tag = open ? l10n.prayerTestifyOpenTag : l10n.prayerTestifyAnsweredTag;
    return Semantics(
      button: true,
      label: '$title. $tag. ${r.text}',
      excludeSemantics: true,
      child: Pressable(
        scale: 0.985,
        onTap: () {
          Haptics.selection();
          Navigator.of(context).pop(r);
        },
        child: Container(
          key: ValueKey('testify-subject-${r.id}'),
          padding: const EdgeInsets.all(14),
          decoration: ShapeDecoration(color: c.background, shape: AppRadius.shape(AppRadius.lg)),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title.isEmpty ? destinationLabel(l10n, r) : title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.footnoteEmphasized.tint(c.secondaryLabel),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          tag,
                          style: AppText.caption1.copyWith(fontWeight: FontWeight.w700, color: open ? c.accentText : c.secondaryLabel),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(r.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadline.copyWith(height: 1.4)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(CupertinoIcons.chevron_forward, size: 16, color: c.tertiaryLabel),
            ],
          ),
        ),
      ),
    );
  }
}
