import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/storage/local_store.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../../core/i18n/i18n.dart';

/// Panneau sombre arrondi, glissé depuis le bas (style des feuilles iOS).
Future<T?> showAppSheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: context.colors.secondaryBackground,
      barrierColor: AppColors.barrierStrong,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: context.colors.opaqueSeparator, borderRadius: BorderRadius.circular(AppRadius.pill)),
              ),
            ),
            const SizedBox(height: 16),
            child,
          ]),
        ),
      ),
    );

/// Vérifie la connexion avant une action réservée (suivre, télécharger, semer).
/// Sans compte : panneau « Connectez-vous pour … » ; renvoie true si l'utilisateur est connecté.
/// [reason] : fin de la phrase, traduite par l'appelant (« aimer ce message » / « like this message »).
Future<bool> requireLogin(BuildContext context, WidgetRef ref, {required String reason}) async {
  if (ref.read(meProvider) != null) return true;
  final go = await showAppSheet<bool>(
    context,
    Builder(
      builder: (sheet) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: context.colors.accentSoft, borderRadius: BorderRadius.circular(AppRadius.lg)),
          child: Icon(CupertinoIcons.heart, color: context.colors.accentText, size: 28),
        ),
        const SizedBox(height: 16),
        Text(context.l10n.sheetLoginTitle(reason),
            maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title2),
        const SizedBox(height: 8),
        Text(
          context.l10n.sheetLoginBody,
          style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Icon(CupertinoIcons.device_phone_portrait, size: 16, color: context.colors.secondaryLabel),
          const SizedBox(width: 8),
          Expanded(child: Text(context.l10n.sheetLoginPhoneOnly, style: AppText.footnote.tint(context.colors.secondaryLabel))),
        ]),
        const SizedBox(height: 20),
        PrimaryButton(label: context.l10n.sheetLoginContinue, onPressed: () => Navigator.of(sheet).pop(true)),
        Center(
          child: CupertinoButton(
            onPressed: () => Navigator.of(sheet).pop(false),
            child: Text(context.l10n.sheetLater, style: AppText.subheadlineEmphasized.tint(context.colors.secondaryLabel)),
          ),
        ),
      ]),
    ),
  );
  if (go == true && context.mounted) {
    await context.push('/login');
  }
  return ref.read(meProvider) != null;
}

/// Choix de l'église locale parmi les branches d'un ministère.
Future<void> showChurchChoice(BuildContext context, WidgetRef ref, OrgDetail detail) async {
  final current = ref.read(localChurchProvider)[detail.org.id] ?? detail.branches.firstOrNull?.id;
  String? picked = current;
  // Branches dans l'ordre de l'arbre, sous-branches indentées
  final ordered = <(BranchSummary, int)>[];
  void walk(String? parent, int depth) {
    for (final b in detail.branches.where((b) => b.parentId == parent)) {
      ordered.add((b, depth));
      walk(b.id, depth + 1);
    }
  }

  walk(null, 0);
  await showAppSheet<void>(
    context,
    StatefulBuilder(
      builder: (sheet, setState) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(context.l10n.sheetLocalChurchTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.title2),
          ),
          RoundIconButton(
            icon: CupertinoIcons.xmark,
            label: context.l10n.commonClose,
            size: 32,
            iconSize: 16,
            background: context.colors.fill,
            onPressed: () => Navigator.of(sheet).pop(),
          ),
        ]),
        const SizedBox(height: 6),
        Text(
          context.l10n.sheetLocalChurchBody(detail.org.name, detail.branches.length),
          style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5),
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.45),
          child: ListView(shrinkWrap: true, children: [
            for (final (b, depth) in ordered)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: () => setState(() => picked = b.id),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 58),
                    padding: EdgeInsets.fromLTRB(14.0 + depth * 20, 10, 14, 10),
                    decoration: BoxDecoration(
                      color: context.colors.tertiaryBackground,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: picked == b.id ? context.colors.accentText : Colors.transparent, width: 2),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(b.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                          if (b.city != null || b.parentId != null)
                            Text(
                              b.parentId == null ? b.city ?? '' : context.l10n.sheetAttachedTo(detail.branches.firstWhere((x) => x.id == b.parentId).name),
                              style: AppText.caption1.tint(context.colors.secondaryLabel),
                            ),
                        ]),
                      ),
                      Icon(
                        picked == b.id ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                        color: picked == b.id ? context.colors.accentText : context.colors.opaqueSeparator,
                        size: 24,
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          label: context.l10n.commonSave,
          onPressed: picked == null
              ? null
              : () {
                  ref.read(localChurchProvider.notifier).set(detail.org.id, picked!);
                  Navigator.of(sheet).pop();
                },
        ),
      ]),
    ),
  );
}
