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
            decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(14)),
            child: Text(
              'Pas d’e-mail de secours ? Contactez le support : nous vérifierons votre identité avec votre église.',
              style: AppText.subheadline.tint(context.colors.secondaryLabel).copyWith(height: 1.5),
            ),
          ),
        ]),
        children: [
          Row(children: [
            for (var i = 0; i < 3; i++) ...[
              Expanded(
                child: Container(height: 4, decoration: BoxDecoration(color: i == 0 ? context.colors.accentText : context.colors.fill, borderRadius: BorderRadius.circular(99))),
              ),
              if (i < 2) const SizedBox(width: 6),
            ],
          ]),
          const SizedBox(height: 22),
          Text('E-mail de secours', style: AppText.footnoteEmphasized.tint(context.colors.secondaryLabel)),
          const SizedBox(height: 8),
          CupertinoTextField(
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            placeholder: 'awa@exemple.com',
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            style: AppText.calloutEmphasized,
            placeholderStyle: AppText.callout.tint(context.colors.tertiaryLabel),
            decoration: BoxDecoration(color: context.colors.fill, borderRadius: BorderRadius.circular(12), border: Border.all(color: context.colors.accentText, width: 2)),
          ),
        ],
      );
}
