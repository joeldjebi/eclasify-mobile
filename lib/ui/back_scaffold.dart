import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'tokens.dart';
import '../core/i18n/i18n.dart';

/// Page simple : chevron retour, grand titre, texte d'introduction, contenu.
/// [onBack] : action du chevron (par défaut, retour à l'écran précédent), ex : étape précédente.
class BackScaffold extends StatelessWidget {
  const BackScaffold(
      {super.key, required this.title, this.lead, required this.children, this.bottom, this.trailing, this.onBack, this.controller});
  final String title;
  final String? lead;
  final List<Widget> children;
  final Widget? bottom;
  final Widget? trailing;
  final VoidCallback? onBack;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                children: [
                  Row(children: [
                    Transform.translate(
                      offset: const Offset(-12, 0),
                      child: CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 44),
                        onPressed: onBack ?? () => context.pop(),
                        child: Icon(CupertinoIcons.chevron_back, color: context.colors.accentText, size: 26, semanticLabel: context.l10n.commonBack),
                      ),
                    ),
                    const Spacer(),
                    ?trailing,
                  ]),
                  const SizedBox(height: 10),
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle.copyWith(height: 1.15)),
                  if (lead != null) ...[
                    const SizedBox(height: 8),
                    Text(lead!, style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5)),
                  ],
                  const SizedBox(height: 22),
                  ...children,
                ],
              ),
            ),
            if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 16), child: bottom),
          ]),
        ),
      );
}
