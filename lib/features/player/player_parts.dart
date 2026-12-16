import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/api/models.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../../core/i18n/i18n.dart';

// Éléments partagés par les lecteurs audio et vidéo.

/// Ligne du ministère sous le titre : logo (ou sigle), nom (ou sigle s'il ne tient pas), sous-titre ; une touche ouvre sa page.
/// [trailing] : bouton « Suivre » (vidéo) ou chevron (audio).
class MinistryRow extends StatelessWidget {
  const MinistryRow({
    super.key,
    required this.org,
    required this.subtitle,
    required this.onTap,
    this.subtitleStyle,
    this.trailing,
    this.avatarSize = 36,
  });
  final OrgSummary org;
  final String subtitle;
  final TextStyle? subtitleStyle;
  final VoidCallback onTap;
  final Widget? trailing;
  final double avatarSize;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Semantics(
            button: true,
            label: context.l10n.playerViewMinistry(org.name),
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(children: [
                  OrgAvatar(seed: org.id, name: org.name, acronym: org.acronym, imageUrl: org.logoUrl, size: avatarSize),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      // Nom complet s'il tient, sinon le sigle du ministère
                      OrgName(org.name, acronym: org.acronym, style: AppText.subheadlineEmphasized),
                      Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: subtitleStyle ?? AppText.caption1.tint(context.colors.secondaryLabel)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 10), trailing!],
      ]);
}

/// Description repliable (3 lignes), comme le bloc description de YouTube.
class ExpandableDescription extends StatefulWidget {
  const ExpandableDescription({super.key, required this.text, this.header});
  final String text;

  /// Ligne d'en-tête (date, références…) affichée au-dessus du texte.
  final String? header;

  @override
  State<ExpandableDescription> createState() => _ExpandableDescriptionState();
}

class _ExpandableDescriptionState extends State<ExpandableDescription> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        expanded: _open,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _open = !_open),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (widget.header != null) ...[
                Text(widget.header!, style: AppText.footnoteEmphasized),
                const SizedBox(height: 4),
              ],
              Text(widget.text,
                  maxLines: _open ? null : 3,
                  overflow: _open ? null : TextOverflow.ellipsis,
                  style: AppText.footnote.tint(context.colors.secondaryLabel).copyWith(height: 1.45)),
              const SizedBox(height: 4),
              Text(_open ? context.l10n.playerReadLess : context.l10n.playerReadMore, style: AppText.footnoteEmphasized.tint(context.colors.accentText)),
            ]),
          ),
        ),
      );
}
