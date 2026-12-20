import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/i18n.dart';
import '../../core/prayer/intercession_state.dart';
import '../../ui/page.dart';
import '../../ui/spinner.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../home/prayer_section.dart' show AnsweredTestimonyCard;
import 'prayer_widgets.dart';

/// « Voir tout » des prières exaucées de l'accueil : tous les témoignages publiés, du plus récent
/// au plus ancien, avec la même carte que l'accueil (texte complet). Lisible sans compte.
class AnsweredTestimoniesScreen extends ConsumerWidget {
  const AnsweredTestimoniesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final state = ref.watch(answeredTestimoniesProvider);
    final notifier = ref.read(answeredTestimoniesProvider.notifier);
    return FixedHeaderPage(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(l10n.prayerHomeAnswered, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle),
            ),
            const SizedBox(height: 4),
            Text(l10n.answeredTestimoniesLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.4)),
          ],
        ),
      ),
      body: PinnedScrollBody(
        storageKey: 'answered-testimonies',
        onRefresh: () => notifier.refresh(),
        slivers: [
          if (state.loading)
            const SliverToBoxAdapter(child: PrayerListSkeleton())
          else if (state.error != null)
            SliverToBoxAdapter(
              child: ErrorView(error: state.error!, onRetry: notifier.refresh),
            )
          else if (state.items.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(icon: CupertinoIcons.checkmark_seal, title: l10n.prayerHomeAnsweredEmpty),
            )
          else ...[
            SliverList.builder(
              itemCount: state.items.length,
              itemBuilder: (context, i) {
                if (i >= state.items.length - 3) WidgetsBinding.instance.addPostFrameCallback((_) => notifier.loadMore());
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: AnsweredTestimonyCard(testimony: state.items[i], maxLines: null, surface: c.secondaryBackground),
                );
              },
            ),
            if (state.loadingMore)
              const SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.all(16), child: AppSpinner()),
              ),
          ],
        ],
      ),
    );
  }
}
