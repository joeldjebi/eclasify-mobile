import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/models.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/storage/local_store.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

/// Panneau sombre arrondi, glissé depuis le bas (style des feuilles iOS).
Future<T?> showAppSheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: const Color(0xFF4A4A4A), borderRadius: BorderRadius.circular(99)),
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
Future<bool> requireLogin(BuildContext context, WidgetRef ref, {required String reason}) async {
  if (ref.read(meProvider) != null) return true;
  final go = await showAppSheet<bool>(
    context,
    Builder(
      builder: (sheet) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(16)),
          child: const Icon(CupertinoIcons.heart, color: AppColors.gold, size: 28),
        ),
        const SizedBox(height: 16),
        Text('Connectez-vous pour $reason',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4, height: 1.25)),
        const SizedBox(height: 8),
        const Text(
          'Avec un compte, vous recevez les nouveaux messages de vos églises, vous téléchargez pour écouter hors ligne et vous pouvez semer.',
          style: TextStyle(fontSize: 15, color: Color(0xFFB3B3B3), height: 1.5),
        ),
        const SizedBox(height: 16),
        const Row(children: [
          Icon(CupertinoIcons.device_phone_portrait, size: 16, color: AppColors.sand),
          SizedBox(width: 8),
          Expanded(child: Text('Juste votre numéro : pas de mot de passe à retenir.', style: TextStyle(fontSize: 13, color: AppColors.sand))),
        ]),
        const SizedBox(height: 20),
        GoldButton(label: 'Continuer avec mon numéro', onPressed: () => Navigator.of(sheet).pop(true)),
        Center(
          child: CupertinoButton(
            onPressed: () => Navigator.of(sheet).pop(false),
            child: const Text('Plus tard', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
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
          const Expanded(
            child: Text('Votre église locale', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
          ),
          RoundIconButton(
            icon: CupertinoIcons.xmark,
            label: 'Fermer',
            size: 32,
            iconSize: 16,
            background: const Color(0xFF2E2E2E),
            onPressed: () => Navigator.of(sheet).pop(),
          ),
        ]),
        const SizedBox(height: 6),
        Text(
          '${detail.org.name} compte ${detail.branches.length} églises. Choisissez celle que vous fréquentez : ses messages et annonces passeront en premier.',
          style: const TextStyle(fontSize: 14, color: Color(0xFFB3B3B3), height: 1.5),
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
                      color: const Color(0xFF262626),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: picked == b.id ? AppColors.gold : Colors.transparent, width: 2),
                    ),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(b.name, style: AppText.headline),
                          if (b.city != null || b.parentId != null)
                            Text(
                              b.parentId == null ? b.city ?? '' : 'Rattachée à ${detail.branches.firstWhere((x) => x.id == b.parentId).name}',
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                        ]),
                      ),
                      Icon(
                        picked == b.id ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                        color: picked == b.id ? AppColors.gold : AppColors.outline,
                        size: 24,
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        GoldButton(
          label: 'Enregistrer',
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
