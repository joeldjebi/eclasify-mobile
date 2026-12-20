import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/i18n.dart';
import '../../core/prayer/intercession_models.dart';
import '../../core/prayer/intercession_repository.dart';
import '../../core/prayer/prayer_models.dart';
import '../../core/prayer/prayer_state.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../prayer/prayer_form_screen.dart' show openPrayerForm;
import '../prayer/testify_flow.dart';
import '../prayer/testimony_widgets.dart' show PrayerTestimonyMediaView;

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

/// Carte de suivi (maquette B) : même bleu plein, texte blanc, dans les deux thèmes (contraste 5,2:1).
const _followBg = Color(0xFF2563EB);
const _followOn = Color(0xFFFFFFFF);
const _followStrong = Color(0xFF1D4ED8);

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
    // Demandes ouvertes du fidèle connecté (la plus récente en tête) : carte de suivi
    final open = ref.watch(myPrayersProvider.select((s) => s.items.where((r) => r.status.isOpen).toList()));
    final cardWidth = (MediaQuery.sizeOf(context).width - 110).clamp(240.0, 300.0);

    Future<void> testify() async {
      if (await startTestimony(context, ref)) ref.invalidate(prayerHighlightsProvider);
    }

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
              padding: EdgeInsets.symmetric(horizontal: open.isNotEmpty ? 12 : 18),
              child: open.isNotEmpty
                  ? _FollowUp(request: open.first, others: open.length - 1)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Kicker(label: l10n.prayerHomeKicker),
                        const SizedBox(height: 10),
                        Semantics(
                          header: true,
                          child: Text(
                            l10n.prayerHomeTitle,
                            style: AppText.title2.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(l10n.prayerHomeLead, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45)),
                        if (h.intercessorsTotal > 0) ...[
                          const SizedBox(height: 14),
                          _Intercessors(faces: h.faces, total: h.intercessorsTotal),
                        ],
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
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 12),
              child: Container(height: 1, color: c.separator),
            ),
            // Prières exaucées : titre, témoignages, puis « Votre prière a été exaucée ? Témoignez »
            Padding(
              padding: const EdgeInsets.only(left: 18, right: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(l10n.prayerHomeAnswered, style: AppText.headline.copyWith(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  if (h.testimonies.isNotEmpty)
                    CupertinoButton(
                      key: const ValueKey('home-prayer-see-all'),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(44, 44),
                      onPressed: () => context.push('/prayer-testimonies'),
                      child: Text(
                        l10n.seeAllButton,
                        style: AppText.subheadline.copyWith(fontWeight: FontWeight.w600, color: c.accentText),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            if (h.testimonies.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Text(
                  l10n.prayerHomeAnsweredEmpty,
                  key: const ValueKey('home-prayer-answered-empty'),
                  style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.45),
                ),
              )
            else ...[
              const SizedBox(height: 4),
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
                          child: AnsweredTestimonyCard(testimony: t, fill: true),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: CupertinoButton(
                key: const ValueKey('home-prayer-testify'),
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 48),
                onPressed: testify,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  width: double.infinity,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: ShapeDecoration(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: c.accent, width: 1.5),
                    ),
                  ),
                  child: Text(
                    l10n.prayerTestifyHomeAction,
                    textAlign: TextAlign.center,
                    style: AppText.subheadline.copyWith(fontWeight: FontWeight.w700, color: c.accentText),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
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

/// Petit titre en capitales, avec la main levée.
class _Kicker extends StatelessWidget {
  const _Kicker({required this.label, this.trailing, this.color});
  final String label;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.colors.accentText;
    return Row(
      children: [
        Icon(CupertinoIcons.hand_raised_fill, size: 16, color: tint),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.footnote.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.6, color: tint),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

/// Suivi de la demande ouverte la plus récente (maquette B) : carte pleine couleur d'accent, qui a
/// prié, dernière prière, journal. Jamais le texte de la demande (l'accueil peut être vu par-dessus
/// l'épaule) : thème, date et destinataire seulement.
class _FollowUp extends StatelessWidget {
  const _FollowUp({required this.request, required this.others});
  final PrayerRequest request;
  final int others;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = request;
    const on = _followOn;
    final soft = on.withValues(alpha: 0.88);
    final engaged = r.intercessors.where((i) => i.status != CommitStatus.withdrawn).toList();
    final prayedInter = engaged.where((i) => i.checkIns > 0).length;
    final churchPrayed = r.hasChurch && r.prayedCount > 0;
    final title = switch ((churchPrayed, prayedInter)) {
      (true, > 0) => l10n.prayerFollowChurchAndInter(prayedInter),
      (true, _) => l10n.prayerFollowChurch,
      (false, > 0) => l10n.prayerFollowInter(prayedInter),
      _ => engaged.isNotEmpty ? l10n.prayerFollowCommitted(engaged.length) : l10n.prayerFollowReceived,
    };
    final nobody = !churchPrayed && prayedInter == 0 && engaged.isEmpty;
    final lastDates = [?r.lastPrayedAt, for (final i in engaged) ?i.lastCheckInAt]..sort();
    final last = lastDates.isEmpty ? null : lastDates.last;
    final to = !r.hasChurch
        ? l10n.prayerFollowToInter
        : r.toIntercessors
        ? l10n.prayerFollowToBoth
        : l10n.prayerFollowToChurch;
    final sent = [
      if (r.need != null) l10n.prayerFollowNeed(r.need!.label),
      if (r.createdAt != null) l10n.prayerFollowSent(formatAgo(r.createdAt), to),
    ].join(' · ');

    return Container(
      key: ValueKey('home-prayer-follow-${r.id}'),
      padding: const EdgeInsets.all(18),
      decoration: ShapeDecoration(color: _followBg, shape: AppRadius.shape(AppRadius.xl)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Kicker(
            label: l10n.prayerFollowKicker,
            color: on.withValues(alpha: 0.85),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: ShapeDecoration(color: on.withValues(alpha: 0.18), shape: const StadiumBorder()),
              child: Text(r.status.label, maxLines: 1, style: AppText.caption1Emphasized.tint(on)),
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: Text(
              title,
              style: AppText.title2.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3, height: 1.25, color: on),
            ),
          ),
          if (nobody) ...[
            const SizedBox(height: 4),
            Text(
              r.toIntercessors ? l10n.prayerFollowReceivedInter : l10n.prayerFollowReceivedChurch,
              style: AppText.subheadline.tint(soft).copyWith(height: 1.45),
            ),
          ],
          if (sent.isNotEmpty) ...[const SizedBox(height: 4), Text(sent, style: AppText.subheadline.tint(soft).copyWith(height: 1.45))],
          if (engaged.isNotEmpty || last != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (engaged.isNotEmpty) ...[
                  _Faces(
                    faces: [for (final i in engaged) IntercessorFace(id: i.id, displayName: i.displayName, photoUrl: i.photoUrl)],
                    ring: _followBg,
                    onAccent: true,
                  ),
                  const SizedBox(width: 10),
                ],
                if (last != null)
                  Expanded(
                    child: Text(
                      l10n.prayerFollowLast(formatAgo(last)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.footnote.tint(soft),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _CardButton(
                  key: const ValueKey('home-prayer-follow-open'),
                  label: l10n.prayerFollowSee,
                  fill: on,
                  text: _followStrong,
                  bold: true,
                  // Journal des prières des intercesseurs ; demande à l'église seule : son détail
                  onPressed: () => context.push(r.toIntercessors ? '/prayers/${r.id}/log' : '/prayers/${r.id}'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CardButton(
                  key: const ValueKey('home-prayer-follow-new'),
                  label: l10n.prayerFollowNew,
                  fill: on.withValues(alpha: 0.16),
                  text: on,
                  onPressed: () => openPrayerForm(context),
                ),
              ),
            ],
          ),
          if (others > 0)
            CupertinoButton(
              key: const ValueKey('home-prayer-follow-more'),
              padding: const EdgeInsets.only(top: 10),
              minimumSize: const Size(44, 44),
              onPressed: () => context.push('/prayers'),
              child: Text(
                l10n.prayerFollowMore(others),
                style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w600, color: on),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bouton de la carte de suivi (coins arrondis comme la maquette, posé sur la couleur d'accent).
class _CardButton extends StatelessWidget {
  const _CardButton({super.key, required this.label, required this.fill, required this.text, required this.onPressed, this.bold = false});
  final String label;
  final Color fill;
  final Color text;
  final bool bold;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      minimumSize: const Size(0, 46),
      borderRadius: BorderRadius.circular(13),
      color: fill,
      onPressed: () {
        Haptics.light();
        onPressed();
      },
      child: Text(
        label,
        maxLines: 2,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: AppText.subheadline.copyWith(fontWeight: bold ? FontWeight.w700 : FontWeight.w600, color: text),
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
              if (faces.isNotEmpty) ...[_Faces(faces: faces), const SizedBox(width: 10)],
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

/// Visages qui se chevauchent (4 au plus), bordés de la couleur du bloc.
class _Faces extends StatelessWidget {
  const _Faces({required this.faces, this.ring, this.onAccent = false});
  final List<IntercessorFace> faces;

  /// Couleur de l'anneau (celle du fond) ; par défaut celle du bloc.
  final Color? ring;

  /// Sur la carte d'accent : initiales couleur d'accent sur fond blanc, comme la maquette.
  final bool onAccent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const size = 30.0;
    const overlap = 9.0;
    final shown = faces.take(4).toList();
    return ExcludeSemantics(
      child: SizedBox(
        width: size + (shown.length - 1) * (size - overlap),
        height: size,
        child: Stack(
          children: [
            for (final (i, f) in shown.indexed)
              Positioned(
                left: i * (size - overlap),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(color: ring ?? c.accentSoft, shape: BoxShape.circle),
                  child: onAccent && (f.photoUrl ?? '').isEmpty
                      ? Container(
                          width: size - 4,
                          height: size - 4,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: _followOn, shape: BoxShape.circle),
                          child: Text(
                            initialsOf(f.displayName),
                            maxLines: 1,
                            textScaler: TextScaler.noScaling,
                            style: AppText.caption2.copyWith(fontSize: 10, fontWeight: FontWeight.w700, color: _followStrong),
                          ),
                        )
                      : Avatar(seed: f.id, name: f.displayName, imageUrl: f.photoUrl, size: size - 4),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Témoignage d'exaucement public : badge, texte entre guillemets (4 lignes au plus sur l'accueil),
/// auteur, ville et intercesseurs. Utilisé dans la rangée de l'accueil et dans « Voir tout ».
class AnsweredTestimonyCard extends StatelessWidget {
  const AnsweredTestimonyCard({super.key, required this.testimony, this.fill = false, this.maxLines = 4, this.surface});
  final HighlightTestimony testimony;

  /// Fond de la carte : blanc sur le bloc bleu de l'accueil (défaut), gris clair sur une page.
  final Color? surface;

  /// Rangée de l'accueil (cartes de même hauteur) : l'auteur est poussé en bas de la carte.
  final bool fill;

  /// Lignes de texte au plus (null : tout le texte, dans « Voir tout »).
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final t = testimony;
    final dark = c.isDark;
    final meta = [
      t.displayName,
      ?t.city,
      if (t.intercessorsCount > 0) l10n.prayerHomeCarriedBy(t.intercessorsCount),
    ].where((s) => s.isNotEmpty).join(' · ');
    final media = t.format.isMedia;
    return Semantics(
      container: true,
      // Voix ou vidéo : le lecteur garde sa propre description (lecture, durée)
      label: media ? null : l10n.prayerHomeTestimonySemantics(t.displayName, t.text),
      excludeSemantics: !media,
      child: Container(
        key: ValueKey('home-prayer-testimony-${t.id}'),
        padding: const EdgeInsets.all(14),
        decoration: ShapeDecoration(color: surface ?? c.background, shape: AppRadius.shape(AppRadius.lg)),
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
            if (media)
              PrayerTestimonyMediaView(testimony: t, compact: true)
            else
              Text(
                l10n.prayerHomeQuote(t.text.trim()),
                maxLines: maxLines,
                overflow: maxLines == null ? null : TextOverflow.ellipsis,
                style: AppText.subheadline.copyWith(height: 1.45),
              ),
            if (fill) const Spacer(),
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
