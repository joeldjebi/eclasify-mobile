import 'package:flutter/widgets.dart';

import '../core/i18n/i18n.dart';
import 'tokens.dart';

/// Petit badge discret « FR » / « EN » : langue d'un message ou d'une série, affiché
/// SEULEMENT quand elle diffère de celle de l'interface (rien sinon, ni quand l'API ne la
/// donne pas). Les messages de l'autre langue restent visibles partout.
class ContentLanguageBadge extends StatelessWidget {
  const ContentLanguageBadge({super.key, required this.language, this.trailingGap = 6, this.leadingGap = 0});

  /// Langue du contenu (« fr », « en ») ; null = inconnue.
  final String? language;

  /// Espace après le badge (dans une ligne de métadonnées), et avant.
  final double trailingGap;
  final double leadingGap;

  /// Le badge s'affiche-t-il pour cette langue de contenu et cette langue d'interface ?
  static bool shows(String? language, String uiLanguage) =>
      language != null && language.isNotEmpty && language.toLowerCase() != uiLanguage;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!shows(language, l10n.localeName)) return const SizedBox.shrink();
    final c = context.colors;
    final code = language!.toLowerCase();
    return Padding(
      padding: EdgeInsetsDirectional.only(start: leadingGap, end: trailingGap),
      child: Semantics(
        label: l10n.contentLanguageBadgeSemantics(code),
        excludeSemantics: true,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: Container(
            key: const ValueKey('content-language-badge'),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
            decoration: ShapeDecoration(
              shape: AppRadius.shape(4, side: BorderSide(color: c.tertiaryLabel, width: 0.8)),
            ),
            child: Text(code.toUpperCase(),
                style: AppText.caption2.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.4, color: c.secondaryLabel, height: 1.2)),
          ),
        ),
      ),
    );
  }
}
