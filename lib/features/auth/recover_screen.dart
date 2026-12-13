import 'package:flutter/cupertino.dart';

import '../../ui/back_scaffold.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';

/// Récupération du compte après un changement de numéro (via l'e-mail de secours).
/// L'API ne propose pas encore cette récupération : l'écran le dit clairement.
class RecoverScreen extends StatelessWidget {
  const RecoverScreen({super.key});

  @override
  Widget build(BuildContext context) => BackScaffold(
        title: 'Récupérer mon compte',
        lead: 'Saisissez l’e-mail de secours ajouté à votre profil. Nous y enverrons un code, puis vous choisirez votre nouveau numéro.',
        bottom: Column(children: [
          GoldButton(
            label: 'Recevoir un code par e-mail',
            onPressed: () => showToast(context, 'La récupération par e-mail sera disponible prochainement.'),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
            child: const Text(
              'Pas d’e-mail de secours ? Contactez le support : nous vérifierons votre identité avec votre église.',
              style: TextStyle(fontSize: 14, color: Color(0xFFB3B3B3), height: 1.5),
            ),
          ),
        ]),
        children: [
          Row(children: [
            for (var i = 0; i < 3; i++) ...[
              Expanded(
                child: Container(height: 4, decoration: BoxDecoration(color: i == 0 ? AppColors.gold : AppColors.chip, borderRadius: BorderRadius.circular(99))),
              ),
              if (i < 2) const SizedBox(width: 6),
            ],
          ]),
          const SizedBox(height: 22),
          const Text('E-mail de secours', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFFB3B3B3))),
          const SizedBox(height: 8),
          CupertinoTextField(
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            placeholder: 'awa@exemple.com',
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            style: const TextStyle(color: AppColors.text, fontSize: 16, fontWeight: FontWeight.w500),
            placeholderStyle: const TextStyle(color: AppColors.textMuted, fontSize: 16),
            decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.gold, width: 2)),
          ),
        ],
      );
}
