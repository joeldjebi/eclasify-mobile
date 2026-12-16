import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/i18n.dart';
import '../../ui/haptics.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';

/// Profil → Langue : « Automatique (langue du téléphone) », Français ou English.
/// Le choix s'applique tout de suite (sans redémarrage) et est enregistré sur le compte
/// si le fidèle est connecté.
Future<void> showLanguageSheet(BuildContext context) => showAppSheet<void>(context, const LanguageSheet());

class LanguageSheet extends ConsumerWidget {
  const LanguageSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final current = ref.watch(languagePrefProvider);
    final options = [
      (LanguagePref.system, l10n.languageAutomatic),
      (LanguagePref.fr, l10n.languageFrench),
      (LanguagePref.en, l10n.languageEnglish),
    ];

    Future<void> choose(LanguagePref p) async {
      if (p == current) return;
      Haptics.selection();
      final synced = await ref.read(languagePrefProvider.notifier).choose(p);
      if (!synced && context.mounted) showBanner(context, context.l10n.languageSyncFailed, kind: BannerKind.notice);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(l10n.languageTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title2),
          ),
        ),
        RoundIconButton(
          icon: CupertinoIcons.xmark,
          label: l10n.commonClose,
          size: 32,
          iconSize: 16,
          background: c.fill,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ]),
      const SizedBox(height: 6),
      Text(l10n.languageSheetHint, style: AppText.subheadline.tint(c.secondaryLabel).copyWith(height: 1.5)),
      const SizedBox(height: 14),
      for (final (p, label) in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            button: true,
            selected: p == current,
            excludeSemantics: true,
            label: label,
            child: GestureDetector(
              key: Key('language.${p.name}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => choose(p),
              child: Container(
                constraints: const BoxConstraints(minHeight: 54),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: c.tertiaryBackground,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: p == current ? c.accentText : Colors.transparent, width: 2),
                ),
                child: Row(children: [
                  Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized)),
                  const SizedBox(width: 10),
                  Icon(
                    p == current ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                    color: p == current ? c.accentText : c.opaqueSeparator,
                    size: 24,
                  ),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}
