import 'package:flutter/cupertino.dart';
import 'package:go_router/go_router.dart';

import '../core/i18n/i18n.dart';
import 'tokens.dart';

/// Chevron « retour » de toutes les pages sans barre de navigation : même icône, même taille,
/// même couleur, zone de toucher de 44 pt. Par défaut, retour à l'écran précédent, ou à
/// [fallback] quand il n'y en a pas (page ouverte par un lien ou une notification).
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.onPressed, this.fallback});

  /// Action du chevron (ex : étape précédente) ; remplace le retour par défaut.
  final VoidCallback? onPressed;

  /// Page ouverte quand il n'y a pas d'écran précédent.
  final String? fallback;

  @override
  Widget build(BuildContext context) => CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: onPressed ??
            () {
              if (context.canPop() || fallback == null) {
                context.pop();
              } else {
                context.go(fallback!);
              }
            },
        child: Icon(CupertinoIcons.chevron_back,
            color: context.colors.accentText, size: AppIconSize.nav, semanticLabel: context.l10n.commonBack),
      );
}
