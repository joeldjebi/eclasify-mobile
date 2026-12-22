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
import '../common/see_all.dart' show SeeAllCard, kShelfMax;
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

/// Bloc « Prière » de l'accueil, sous « Reprendre l'écoute » : un seul bloc, avec en haut deux
/// onglets discrets « Prière » | « Prières exaucées » (libellés soulignés, pas de segmented control).
/// 1. onglet « Prière » (par défaut) : accroche (ou suivi de la demande en cours), intercesseurs,
///    un seul bouton « Demander la prière » et le lien vers le mur ; jamais vide ;
/// 2. onglet « Prières exaucées » : témoignages publics, puis une carte « Témoignez » réservée au
///    fidèle qui a une demande dont témoigner. Rien à montrer (aucun témoignage, rien dont
///    témoigner) : pas d'onglets du tout, seulement le contenu « Prière ».
class HomePrayerSection extends ConsumerStatefulWidget {
  const HomePrayerSection({super.key});

  @override
  ConsumerState<HomePrayerSection> createState() => _HomePrayerSectionState();
}

class _HomePrayerSectionState extends ConsumerState<HomePrayerSection> {
  bool _answeredTab = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final h = ref.watch(prayerHighlightsProvider).value ?? const PrayerHighlights();
    // Demandes ouvertes du fidèle connecté (la plus récente en tête) : carte de suivi
    final open = ref.watch(myPrayersProvider.select((s) => s.items.where((r) => r.status.isOpen).toList()));
    // « Témoignez » : seulement pour un fidèle connecté qui a une demande dont il peut témoigner
    // (ouverte, ou exaucée sans témoignage). Invité ou aucune demande : pas d'invitation.
    final canTestify = ref.watch(myPrayersProvider.select((s) => s.hasMore || s.items.any(canTestifyAbout)));
    final width = MediaQuery.sizeOf(context).width;
    final cardWidth = (width - 56).clamp(240.0, 320.0);

    Future<void> testify() async {
      if (await startTestimony(context, ref)) ref.invalidate(prayerHighlightsProvider);
    }

    final testimonies = h.testimonies;
    final showAnswered = testimonies.isNotEmpty || canTestify;
    final onAnswered = showAnswered && _answeredTab;

    final prayerCard = Padding(
      key: const ValueKey('prayer-tab-content'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Container(
        key: const ValueKey('home-prayer'),
        padding: EdgeInsets.fromLTRB(open.isNotEmpty ? 12 : 18, open.isNotEmpty ? 12 : 20, open.isNotEmpty ? 12 : 18, 8),
        decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.xl)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (open.isNotEmpty)
              _FollowUp(request: open.first, others: open.length - 1)
            else ...[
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
            const SizedBox(height: 6),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: open.isNotEmpty ? 6 : 0),
              child: _WallLink(onTap: () => context.push('/prayer-wall')),
            ),
          ],
        ),
      ),
    );

    final answered = Padding(
      key: const ValueKey('home-prayer-answered'),
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (testimonies.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: CupertinoButton(
                  key: const ValueKey('home-prayer-see-all'),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(44, 36),
                  onPressed: () => context.push('/prayer-testimonies'),
                  child: Text(
                    l10n.seeAllButton,
                    style: AppText.subheadline.copyWith(fontWeight: FontWeight.w600, color: c.accentText),
                  ),
                ),
              ),
            ),
          if (testimonies.isEmpty)
            // Pas encore de témoignage publié : l'invitation seule, sur toute la largeur
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _TestifyCard(onTap: testify, wide: true),
            )
          else
            SingleChildScrollView(
              key: const ValueKey('home-prayer-testimonies'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              // Cartes de même hauteur (la plus haute fixe la rangée)
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, t) in testimonies.take(kShelfMax).indexed) ...[
                      if (i > 0) const SizedBox(width: 12),
                      SizedBox(width: cardWidth, child: AnsweredTestimonyCard(testimony: t, fill: true)),
                    ],
                    // 10 cartes au plus ; s'il y en a davantage, la 11e est « Voir tout »
                    if (testimonies.length > kShelfMax) ...[
                      const SizedBox(width: 12),
                      SeeAllCard(key: const ValueKey('home-prayer-testimonies-see-all'), width: 120, onTap: () => context.push('/prayer-testimonies')),
                    ],
                    if (canTestify) ...[
                      const SizedBox(width: 12),
                      SizedBox(width: (cardWidth * 0.72).clamp(200.0, 240.0), child: _TestifyCard(onTap: testify)),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showAnswered)
          _PrayerTabs(
            answeredSelected: onAnswered,
            onSelect: (answeredTab) {
              if (answeredTab != _answeredTab) {
                Haptics.selection();
                setState(() => _answeredTab = answeredTab);
              }
            },
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [
                for (final w in previous) Positioned(top: 0, left: 0, right: 0, child: w),
                ?current,
              ],
            ),
            child: onAnswered ? answered : prayerCard,
          ),
        ),
      ],
    );
  }
}

/// Onglets discrets « Prière » | « Prières exaucées » : deux libellés texte, un trait fin sous
/// l'onglet actif (style iOS discret). Retour à la ligne si la taille de texte est très grande.
class _PrayerTabs extends StatelessWidget {
  const _PrayerTabs({required this.answeredSelected, required this.onSelect});
  final bool answeredSelected;
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Wrap(
        spacing: 22,
        children: [
          _PrayerTab(
            key: const ValueKey('home-prayer-tab-prayer'),
            label: l10n.prayerHomeTabPrayer,
            selected: !answeredSelected,
            onTap: () => onSelect(false),
          ),
          _PrayerTab(
            key: const ValueKey('home-prayer-tab-answered'),
            label: l10n.prayerHomeAnswered,
            selected: answeredSelected,
            onTap: () => onSelect(true),
          ),
        ],
      ),
    );
  }
}

class _PrayerTab extends StatelessWidget {
  const _PrayerTab({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: IntrinsicWidth(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 180),
                  style: AppText.subheadline.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? c.label : c.secondaryLabel,
                  ),
                  child: Text(label, textAlign: TextAlign.center),
                ),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 2,
                  decoration: BoxDecoration(
                    color: selected ? c.accentText : const Color(0x00000000),
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Invitation à témoigner, en fin de rangée « Prières exaucées » (ou seule, sur toute la largeur,
/// tant qu'aucun témoignage n'est publié) : même cadre que les cartes témoignage, ton d'accent.
class _TestifyCard extends StatelessWidget {
  const _TestifyCard({required this.onTap, this.wide = false});
  final VoidCallback onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final icon = Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
      child: Icon(CupertinoIcons.checkmark_seal_fill, size: 20, color: c.accentText),
    );
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.prayerHomeTestifyTitle, style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w700, height: 1.3)),
        const SizedBox(height: 4),
        Text(l10n.prayerHomeTestifyText, style: AppText.footnote.tint(c.secondaryLabel).copyWith(height: 1.4)),
      ],
    );
    final action = Text(
      l10n.prayerHomeTestifyAction,
      style: AppText.subheadlineEmphasized.copyWith(fontWeight: FontWeight.w600, color: c.accentText),
    );
    return Semantics(
      button: true,
      label: '${l10n.prayerHomeTestifyTitle}. ${l10n.prayerHomeTestifyText}',
      excludeSemantics: true,
      child: Pressable(
        scale: 0.98,
        onTap: () {
          Haptics.selection();
          onTap();
        },
        child: Container(
          key: const ValueKey('home-prayer-testify'),
          padding: const EdgeInsets.all(14),
          decoration: ShapeDecoration(
            color: c.secondaryBackground,
            shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator, width: 0.5)),
          ),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    icon,
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [texts, const SizedBox(height: 8), action])),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [icon, const SizedBox(height: 10), texts, const Spacer(), const SizedBox(height: 10), action],
                ),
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

/// Témoignage d'exaucement public, au style des témoignages de l'accueil : badge « Prière
/// exaucée », texte entre guillemets (5 lignes au plus sur l'accueil), puis l'auteur (avatar,
/// nom) avec la ville et le nombre d'intercesseurs. Rangée de l'accueil et « Voir tout ».
class AnsweredTestimonyCard extends StatelessWidget {
  const AnsweredTestimonyCard({super.key, required this.testimony, this.fill = false, this.maxLines = 5, this.surface});
  final HighlightTestimony testimony;

  /// Fond de la carte (par défaut celui des cartes de l'accueil).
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
      ?t.city,
      if (t.intercessorsCount > 0) l10n.prayerHomeCarriedBy(t.intercessorsCount),
    ].where((s) => s.isNotEmpty).join(' · ');
    final media = t.format.isMedia;
    final fg = dark ? _answeredFgDark : _answeredFgLight;
    return Semantics(
      container: true,
      // Voix ou vidéo : le lecteur garde sa propre description (lecture, durée)
      label: media ? null : l10n.prayerHomeTestimonySemantics(t.displayName, t.text),
      excludeSemantics: !media,
      child: Container(
        key: ValueKey('home-prayer-testimony-${t.id}'),
        padding: const EdgeInsets.all(14),
        decoration: ShapeDecoration(
          color: surface ?? c.secondaryBackground,
          shape: AppRadius.shape(AppRadius.lg, side: BorderSide(color: c.separator, width: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: ShapeDecoration(color: dark ? _answeredBgDark : _answeredBgLight, shape: AppRadius.shape(AppRadius.pill)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.checkmark_alt, size: 14, color: fg),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      l10n.prayerHomeAnsweredBadge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption1.copyWith(fontWeight: FontWeight.w700, color: fg),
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
                style: AppText.callout.copyWith(fontWeight: FontWeight.w600, height: 1.35, letterSpacing: -0.2),
              ),
            if (fill) const Spacer(),
            const SizedBox(height: 12),
            Row(
              children: [
                Avatar(seed: t.id, name: t.displayName, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(t.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnoteEmphasized.tint(c.label)),
                      if (meta.isNotEmpty)
                        Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(c.secondaryLabel)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Lien vers le mur de prière, en bas de la carte « Prière ».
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
              Icon(CupertinoIcons.chevron_forward, size: 16, color: c.accentText),
            ],
          ),
        ),
      ),
    );
  }
}
