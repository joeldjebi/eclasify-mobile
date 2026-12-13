import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'tokens.dart';

/// Page simple : chevron retour, grand titre, texte d'introduction, contenu.
class BackScaffold extends StatelessWidget {
  const BackScaffold({super.key, required this.title, this.lead, required this.children, this.bottom, this.trailing});
  final String title;
  final String? lead;
  final List<Widget> children;
  final Widget? bottom;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                children: [
                  Row(children: [
                    Transform.translate(
                      offset: const Offset(-12, 0),
                      child: CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 44),
                        onPressed: () => context.pop(),
                        child: const Icon(CupertinoIcons.chevron_back, color: Colors.white, size: 24, semanticLabel: 'Retour'),
                      ),
                    ),
                    const Spacer(),
                    ?trailing,
                  ]),
                  const SizedBox(height: 10),
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.largeTitle.copyWith(height: 1.15)),
                  if (lead != null) ...[
                    const SizedBox(height: 8),
                    Text(lead!, style: AppText.subheadline.secondary.copyWith(height: 1.5)),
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
