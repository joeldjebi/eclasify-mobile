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
            color: context.colors.danger,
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
          Text('Un code de confirmation vous sera envoyé par SMS.', style: AppText.caption1.tint(context.colors.tertiaryLabel)),
        ]),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('SERA SUPPRIMÉ', style: AppText.footnoteEmphasized.tint(context.colors.danger)),
              const SizedBox(height: 6),
              for (final item in const [
                'Votre profil et votre numéro',
                'Vos églises et séries suivies',
                'Vos téléchargements et votre historique',
                'Vos notifications',
              ])
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 30),
                  child: Row(children: [
                    Container(width: 6, height: 6, decoration: BoxDecoration(color: context.colors.danger, shape: BoxShape.circle)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(item, style: AppText.subheadline)),
                  ]),
                ),
              const SizedBox(height: 12),
              Text('SERA CONSERVÉ', style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
              const SizedBox(height: 6),
              Text('Les reçus de vos semences, sans votre nom ni votre numéro, pour la comptabilité des églises.',
                  style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5)),
            ]),
          ),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: () => setState(() => _checked = !_checked),
            child: Row(children: [
              Icon(_checked ? CupertinoIcons.checkmark_square_fill : CupertinoIcons.square,
                  color: _checked ? context.colors.danger : context.colors.opaqueSeparator, size: 26),
              const SizedBox(width: 12),
              const Expanded(child: Text('Je comprends que la suppression est définitive.', style: AppText.subheadline)),
            ]),
          ),
        ],
      );
}
