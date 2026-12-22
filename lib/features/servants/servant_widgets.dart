import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/catalog.dart';
import '../../core/api/friendly_errors.dart';
import '../../core/api/models.dart' show ServantRef, Teaching;
import '../../core/config.dart';
import '../../core/i18n/i18n.dart';
import '../../core/servants/servant_models.dart';
import '../../core/servants/servant_repository.dart';
import '../../core/servants/servant_state.dart';
import '../../core/storage/local_store.dart';
import '../../ui/net_image.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';
import '../prayer/intercession_widgets.dart' show showReportSheet;

/// Icône d'un type de serviteur (clé fournie par l'API), repli générique.
IconData servantIcon(String key) => switch (key.trim().toLowerCase()) {
      'book' => CupertinoIcons.book,
      'flame' => CupertinoIcons.flame,
      'cross' => CupertinoIcons.plus,
      'dove' => CupertinoIcons.paperplane,
      'hands' => CupertinoIcons.hand_raised,
      'mic' => CupertinoIcons.mic,
      'music' => CupertinoIcons.music_note_2,
      'star' => CupertinoIcons.star,
      _ => CupertinoIcons.person_crop_circle,
    };

/// Ouvre une adresse hors de l'app (remplaçable dans les tests).
final servantLinkOpenerProvider = Provider<Future<bool> Function(Uri url)>((_) => (url) => launchUrl(url, mode: LaunchMode.externalApplication));

/// Ouvre pro.eclesify.com (inscription et gestion d'une église).
Future<void> openProSite(WidgetRef ref) async {
  try {
    await ref.read(servantLinkOpenerProvider)(proUrl);
  } catch (_) {}
}

/// Pastille du type (« Pasteur », « Prophète »…), avec son icône.
class ServantTypeBadge extends StatelessWidget {
  const ServantTypeBadge({super.key, required this.type, this.small = false});
  final ServantType type;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 7 : 9, vertical: small ? 2 : 3),
      decoration: ShapeDecoration(color: c.accentSoft, shape: const StadiumBorder()),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(servantIcon(type.iconKey), size: small ? 12 : 14, color: c.accentText),
        const SizedBox(width: 4),
        Flexible(child: Text(type.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: (small ? AppText.caption1 : AppText.footnote).copyWith(fontWeight: FontWeight.w600, color: c.accentText))),
      ]),
    );
  }
}

/// « Vérifié » : sceau et libellé.
class ServantVerifiedLabel extends StatelessWidget {
  const ServantVerifiedLabel({super.key});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        const VerifiedBadge(size: 14),
        const SizedBox(width: 4),
        Text(context.l10n.servantVerified, style: AppText.footnote.tint(context.colors.accentText).copyWith(fontWeight: FontWeight.w600)),
      ]);
}

/// Carte d'un serviteur : photo, nom, type, ville, abonnés, badge vérifié.
class ServantCard extends StatelessWidget {
  const ServantCard({super.key, required this.servant, this.width});
  final PublicServant servant;

  /// Largeur fixe (rangée horizontale d'Explorer) ; null : toute la largeur.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final s = servant;
    return Pressable(
      scale: 0.985,
      onTap: () => context.push('/servants/${Uri.encodeComponent(s.slug.isEmpty ? s.id : s.slug)}'),
      child: Container(
        key: ValueKey('servant-${s.id}'),
        width: width,
        padding: const EdgeInsets.all(14),
        decoration: ShapeDecoration(color: c.secondaryBackground, shape: AppRadius.shape(AppRadius.lg)),
        child: Row(children: [
          Avatar(seed: s.id, name: s.displayName, imageUrl: s.photoUrl, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(s.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized)),
                if (s.verified) ...[const SizedBox(width: 5), const VerifiedBadge()],
              ]),
              const SizedBox(height: 3),
              Align(alignment: AlignmentDirectional.centerStart, child: ServantTypeBadge(type: s.type, small: true)),
              const SizedBox(height: 3),
              Text(
                [if ((s.city ?? '').isNotEmpty) s.city!, l10n.servantFollowers(s.followers)].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption1.tint(c.secondaryLabel),
              ),
            ]),
          ),
          Icon(CupertinoIcons.chevron_forward, size: 16, color: c.tertiaryLabel),
        ]),
      ),
    );
  }
}

/// Étiquette d'un champ de formulaire.
class ServantFieldLabel extends StatelessWidget {
  const ServantFieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Semantics(header: true, child: Text(text, style: AppText.subheadlineEmphasized)),
      );
}

/// Champ de texte du formulaire.
Widget servantField(BuildContext context, TextEditingController ctrl, String placeholder,
    {Key? key, int minLines = 1, int? maxLength, TextInputType? type, ValueChanged<String>? onChanged}) {
  final c = context.colors;
  final url = type == TextInputType.url;
  return CupertinoTextField(
    key: key,
    controller: ctrl,
    placeholder: placeholder,
    minLines: minLines,
    maxLines: minLines == 1 ? 1 : 8,
    maxLength: maxLength,
    onChanged: onChanged,
    keyboardType: type ?? (minLines > 1 ? TextInputType.multiline : TextInputType.text),
    textCapitalization: url ? TextCapitalization.none : TextCapitalization.sentences,
    autocorrect: !url,
    padding: const EdgeInsets.all(12),
    style: AppText.body.tint(c.label),
    placeholderStyle: AppText.body.tint(c.tertiaryLabel),
    decoration: BoxDecoration(color: c.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: c.separator)),
  );
}

bool isHttpsUrl(String url) {
  final u = Uri.tryParse(url.trim());
  return u != null && u.scheme == 'https' && u.host.isNotEmpty;
}

/// Libellé d'un réseau (clé de `links`).
String servantLinkLabel(BuildContext context, String key) => switch (key) {
      'facebook' => 'Facebook',
      'youtube' => 'YouTube',
      'instagram' => 'Instagram',
      'tiktok' => 'TikTok',
      _ => context.l10n.servantLinkWebsite,
    };

IconData servantLinkIcon(String key) => switch (key) {
      'website' => CupertinoIcons.globe,
      'youtube' => CupertinoIcons.play_rectangle,
      _ => CupertinoIcons.link,
    };

/// Bloc « Votre ministère passe par votre église » avec le bouton vers pro.eclesify.com.
class ServantChurchNotice extends ConsumerWidget {
  const ServantChurchNotice({super.key, this.churchName, this.title, this.body});

  /// Nom de l'église ; sans nom : le texte général (« Si vous dirigez une église… »).
  final String? churchName;
  final String? title;
  final String? body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final named = (churchName ?? '').isNotEmpty;
    return Container(
      key: const ValueKey('servant-church-notice'),
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(color: c.accentSoft, shape: AppRadius.shape(AppRadius.lg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(CupertinoIcons.building_2_fill, size: 22, color: c.accentText),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title ?? (named ? l10n.servantChurchTitle : l10n.servantChurchYesTitle), style: AppText.headline),
              const SizedBox(height: 4),
              Text(body ?? (named ? l10n.servantChurchBody(churchName!) : l10n.servantChurchYesBody), style: AppText.subheadline.copyWith(height: 1.45)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        PrimaryButton(key: const ValueKey('servant-open-pro'), label: l10n.servantChurchCta, onPressed: () => openProSite(ref)),
      ]),
    );
  }
}

/// Icône de l'onglet « Mon espace » : la photo du serviteur en rond (cerclée quand l'onglet est
/// ouvert), à défaut une icône de personne.
class ServantTabIcon extends ConsumerWidget {
  const ServantTabIcon({super.key, required this.selected, this.size = 24});
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final url = ref.watch(servantProfileProvider.select((p) => p.value?.photoUrl));
    final color = selected ? c.label : c.secondaryLabel;
    final fallback = Icon(selected ? CupertinoIcons.person_crop_circle_fill : CupertinoIcons.person_crop_circle, size: size, color: color);
    if (url == null || url.isEmpty) return fallback;
    return Container(
      key: const ValueKey('servant-tab-photo'),
      width: size,
      height: size,
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color, width: selected ? 1.5 : 1)),
      child: ClipOval(child: NetImage(url: url, width: size - 3, height: size - 3, placeholder: fallback, error: fallback)),
    );
  }
}

/// Suit ou ne suit plus un serviteur depuis un lecteur ou une carte (connexion requise pour suivre).
/// L'abonnement est enregistré par l'API ; le téléphone retient le serviteur pour « Abonnements ».
Future<void> toggleServantFollow(BuildContext context, WidgetRef ref, ServantRef s) async {
  final notifier = ref.read(followedServantsProvider.notifier);
  final following = notifier.isFollowing(s.id);
  // Suivi au démarrage, sans compte, pas encore envoyé : on l'oublie simplement
  if (following && notifier.pending.contains(s.id)) {
    notifier.set(s, false);
    return;
  }
  if (!following && !await requireLogin(context, ref, reason: context.l10n.servantFollowReason(s.displayName))) return;
  try {
    final repo = ref.read(servantRepositoryProvider);
    if (following) {
      await repo.unfollow(s.id);
    } else {
      await repo.follow(s.id);
    }
    notifier.set(s, !following);
  } catch (e) {
    if (context.mounted) showBanner(context, friendlyMessage(e));
  }
}

/// « Prophète ✓ » : le type du serviteur et le badge vérifié, à la place de « SIGLE ✓ » d'une église.
class ServantTag extends StatelessWidget {
  const ServantTag({super.key, required this.servant, this.style, this.badgeSize = 12});
  final ServantRef servant;
  final TextStyle? style;
  final double badgeSize;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: Text(servant.typeName ?? context.l10n.servantSectionTitleSingle,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: style ?? AppText.caption1.tint(context.colors.secondaryLabel)),
        ),
        if (servant.verified) ...[const SizedBox(width: 3), VerifiedBadge(size: badgeSize)],
      ]);
}

/// Signale un message de serviteur (motif de 3 à 500 caractères) ; connexion requise.
Future<void> reportServantTeaching(BuildContext context, WidgetRef ref, Teaching t) async {
  if (!await requireLogin(context, ref, reason: context.l10n.servantReportTeachingReason)) return;
  if (!context.mounted) return;
  await showReportSheet(
    context,
    id: t.id,
    name: t.title,
    send: (ref, id, reason) => ref.read(catalogProvider).reportTeaching(id, reason),
    alreadyText: context.l10n.servantReportTeachingAlready,
  );
}
