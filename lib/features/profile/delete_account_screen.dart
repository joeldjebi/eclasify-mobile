import 'package:flutter/cupertino.dart';

import '../../ui/back_scaffold.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

/// Suppression du compte (exigée par l'App Store et Google Play).
/// L'API ne la propose pas encore : la confirmation le dit clairement.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});
  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  bool _checked = false;

  @override
  Widget build(BuildContext context) => BackScaffold(
        title: 'Supprimer mon compte',
        lead: 'Cette action est définitive. Vous pourrez toujours écouter sans compte.',
        bottom: Column(children: [
          GoldButton(
            label: 'Supprimer mon compte',
            color: AppColors.danger,
            onPressed: !_checked
                ? null
                : () => showCupertinoDialog<void>(
                      context: context,
                      builder: (d) => CupertinoAlertDialog(
                        title: const Text('Bientôt disponible'),
                        content: const Text('La suppression du compte sera disponible dans une prochaine version. Votre compte n’a pas été modifié.'),
                        actions: [CupertinoDialogAction(onPressed: () => Navigator.pop(d), child: const Text('OK'))],
                      ),
                    ),
          ),
          const SizedBox(height: 8),
          const Text('Un code de confirmation vous sera envoyé par SMS.', style: TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
        ]),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('SERA SUPPRIMÉ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.danger)),
              const SizedBox(height: 6),
              for (final item in const [
                'Votre profil et votre numéro',
                'Vos églises et séries suivies',
                'Vos téléchargements et votre historique',
                'Vos notifications',
              ])
                SizedBox(
                  height: 30,
                  child: Row(children: [
                    Container(width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.danger, shape: BoxShape.circle)),
                    const SizedBox(width: 10),
                    Text(item, style: const TextStyle(fontSize: 14)),
                  ]),
                ),
              const SizedBox(height: 12),
              const Text('SERA CONSERVÉ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              const Text('Les reçus de vos semences, sans votre nom ni votre numéro, pour la comptabilité des églises.',
                  style: TextStyle(fontSize: 14, color: Color(0xFFB3B3B3), height: 1.5)),
            ]),
          ),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: () => setState(() => _checked = !_checked),
            child: Row(children: [
              Icon(_checked ? CupertinoIcons.checkmark_square_fill : CupertinoIcons.square,
                  color: _checked ? AppColors.danger : AppColors.outline, size: 26),
              const SizedBox(width: 12),
              const Expanded(child: Text('Je comprends que la suppression est définitive.', style: TextStyle(fontSize: 14))),
            ]),
          ),
        ],
      );
}
