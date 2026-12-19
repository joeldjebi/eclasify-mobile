import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/i18n.dart';
import '../../core/prayer/intercession_models.dart';
import '../../core/prayer/intercession_repository.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/prayer_form_screen.dart' show openPrayerForm;

/// Bloc « Prière » de l'accueil : intercesseurs et derniers témoignages d'exaucement publics.
final prayerHighlightsProvider = FutureProvider<PrayerHighlights>((ref) async {
  ref.watch(appLanguageProvider); // « Un fidèle » / « A believer » : rechargé au changement de langue
  return ref.read(intercessionRepositoryProvider).highlights();
});

/// Badge « Prière exaucée » : vert lisible dans les deux thèmes.
const _answeredFgLight = Color(0xFF05603A);
const _answeredBgLight = Color(0xFFE7F6EE);
const _answeredFgDark = Color(0xFF75E0A7);
const _answeredBgDark = Color(0xFF0B2A1C);

/// Bloc « Prière » de l'accueil, sous « Reprendre l'écoute » : la demande de prière et, dessous,
/// les témoignages de prières exaucées qui lui donnent du poids. Sans données (chargement, hors
/// connexion, aucun témoignage encore), il garde le texte et le bouton : jamais vide.
class HomePrayerSection extends ConsumerWidget {
  const HomePrayerSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final h = ref.watch(prayerHighlightsProvider).value ?? const PrayerHighlights();
    final cardWidth = (MediaQuery.sizeOf(context).width - 110).clamp(240.0, 300.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Container(
        key: const ValueKey('home-prayer'),
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.xl)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(CupertinoIcons.hand_raised_fill, size: 16, color: c.accentText),
                      const SizedBox(width: 6),
                      Text(
                        l10n.prayerHomeKicker.toUpperCase(),
                        style: AppText.footnote.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.accentText),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    header: true,
                    child: Text(l10n.prayerHomeTitle, style: AppText.title2.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                  ),
                  const SizedBox(height: 6),
                  Text(l10n.prayerHomeLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45)),
                  if (h.intercessorsTotal > 0) ...[const SizedBox(height: 14), _Intercessors(faces: h.faces, total: h.intercessorsTotal)],
                  const SizedBox(height: 16),
                  PrimaryButton(
                    key: const ValueKey('home-prayer-ask'),
                    label: l10n.prayerHomeEntryAction,
                    icon: CupertinoIcons.hand_raised_fill,
                    height: 50,
                    onPressed: () => openPrayerForm(context),
                  ),
                ],
              ),
            ),
            if (h.testimonies.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
                child: Container(height: 1, color: c.separator),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Semantics(
                  header: true,
                  child: Text(l10n.prayerHomeAnswered, style: AppText.headline.copyWith(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                key: const ValueKey('home-prayer-testimonies'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, t) in h.testimonies.indexed) ...[
                        if (i > 0) const SizedBox(width: 12),
                        SizedBox(
                          width: cardWidth,
                          child: _AnsweredCard(testimony: t),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _WallLink(onTap: () => context.push('/prayer-wall')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Quelques visages d'intercesseurs validés et leur nombre ; ouvre l'annuaire.
class _Intercessors extends StatelessWidget {
  const _Intercessors({required this.faces, required this.total});
  final List<IntercessorFace> faces;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = context.l10n.prayerHomeIntercessors(total);
    const size = 30.0;
    const overlap = 9.0;
    final shown = faces.take(4).toList();
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        scale: 0.98,
        onTap: () {
          Haptics.selection();
          context.push('/intercessors');
        },
        child: ConstrainedBox(
          key: const ValueKey('home-prayer-intercessors'),
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              if (shown.isNotEmpty) ...[
                SizedBox(
                  width: size + (shown.length - 1) * (size - overlap),
                  height: size,
                  child: Stack(
                    children: [
                      for (final (i, f) in shown.indexed)
                        Positioned(
                          left: i * (size - overlap),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
                            child: Avatar(seed: f.id, name: f.displayName, imageUrl: f.photoUrl, size: size - 4),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.tint(c.label)),
              ),
              Icon(CupertinoIcons.chevron_forward, size: 14, color: c.tertiaryLabel),
            ],
          ),
        ),
      ),
    );
  }
}

/// Témoignage d'exaucement public : badge, texte (4 lignes au plus), auteur et intercesseurs.
class _AnsweredCard extends StatelessWidget {
  const _AnsweredCard({required this.testimony});
  final HighlightTestimony testimony;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final t = testimony;
    final dark = c.isDark;
    final meta = [
      t.displayName,
      if (t.intercessorsCount > 0) l10n.prayerHomeCarriedBy(t.intercessorsCount),
    ].where((s) => s.isNotEmpty).join(' · ');
    return Semantics(
      container: true,
      label: l10n.prayerHomeTestimonySemantics(t.displayName, t.text),
      excludeSemantics: true,
      child: Container(
        key: ValueKey('home-prayer-testimony-${t.id}'),
        padding: const EdgeInsets.all(14),
        decoration: ShapeDecoration(color: c.background, shape: AppRadius.shape(AppRadius.lg)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: ShapeDecoration(color: dark ? _answeredBgDark : _answeredBgLight, shape: AppRadius.shape(AppRadius.pill)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.checkmark_alt, size: 13, color: dark ? _answeredFgDark : _answeredFgLight),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      l10n.prayerHomeAnsweredBadge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption1.copyWith(fontWeight: FontWeight.w700, color: dark ? _answeredFgDark : _answeredFgLight),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(t.text, maxLines: 4, overflow: TextOverflow.ellipsis, style: AppText.subheadline.copyWith(height: 1.45)),
            const Spacer(),
            if (meta.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Lien vers le mur de prière, en bas du bloc.
class _WallLink extends StatelessWidget {
  const _WallLink({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = context.l10n.prayerHomeWallLink;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        scale: 0.98,
        onTap: () {
          Haptics.selection();
          onTap();
        },
        child: ConstrainedBox(
          key: const ValueKey('home-prayer-wall'),
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w600, color: c.accentText),
                ),
              ),
              Icon(CupertinoIcons.chevron_forward, size: 15, color: c.accentText),
            ],
          ),
        ),
      ),
    );
  }
}
