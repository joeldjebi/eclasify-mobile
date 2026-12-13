import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../ui/back_scaffold.dart';
import '../../ui/tokens.dart';

/// « Mot de passe oublié » des fidèles : il n'y a pas de mot de passe, seulement un code SMS.
class CodeHelpScreen extends StatefulWidget {
  const CodeHelpScreen({super.key, this.phone});
  final String? phone;
  @override
  State<CodeHelpScreen> createState() => _CodeHelpScreenState();
}

class _CodeHelpScreenState extends State<CodeHelpScreen> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final options = [
      (id: 'sms', tag: 'SMS', title: 'Renvoyer le SMS', desc: 'Revenez à l’écran précédent et demandez un nouveau code', done: 'Revenez à l’écran précédent pour demander un nouveau code.'),
      (id: 'voice', tag: 'TÉL', title: 'Recevoir un appel vocal', desc: 'Un appel automatique vous dicte le code', done: 'L’appel vocal sera disponible avec le fournisseur SMS.'),
      (id: 'mail', tag: '@', title: 'Recevoir le code par e-mail', desc: 'Sur votre e-mail de secours', done: 'L’envoi par e-mail sera disponible prochainement.'),
      (id: 'edit', tag: '07', title: 'Vérifier le numéro saisi', desc: 'Une erreur de chiffre est vite arrivée', done: 'Revenez à l’écran précédent pour corriger le numéro.'),
    ];
    final picked = options.where((o) => o.id == _picked).firstOrNull;
    return BackScaffold(
      title: 'Vous n’avez pas reçu le code ?',
      lead: widget.phone == null
          ? 'Choisissez une autre façon de le recevoir.'
          : 'Il a été envoyé au ${widget.phone}. Choisissez une autre façon de le recevoir.',
      bottom: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.colors.secondaryBackground, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Vous n’avez plus accès à ce numéro ?', style: AppText.subheadline.tint(context.colors.secondaryLabel)),
          CupertinoButton(
            padding: const EdgeInsets.only(top: 6),
            minimumSize: const Size(0, 0),
            onPressed: () => context.push('/recover'),
            child: Text('J’ai changé de numéro', style: AppText.subheadlineEmphasized.tint(context.colors.accentText)),
          ),
        ]),
      ),
      children: [
        for (final o in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GestureDetector(
              onTap: () {
                if (o.id == 'sms' || o.id == 'edit') {
                  context.pop();
                } else {
                  setState(() => _picked = o.id);
                }
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 72),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: context.colors.secondaryBackground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _picked == o.id ? context.colors.accentText : Colors.transparent, width: 2),
                ),
                child: Row(children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: context.colors.accentSoft, borderRadius: BorderRadius.circular(12)),
                    child: Text(o.tag, style: AppText.caption1Emphasized.tint(context.colors.accentText).tabular),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.subheadlineEmphasized),
                      const SizedBox(height: 3),
                      Text(o.desc, style: AppText.footnote.tint(context.colors.secondaryLabel).copyWith(height: 1.4)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        if (picked != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              Icon(CupertinoIcons.info_circle, size: 18, color: context.colors.accentText),
              const SizedBox(width: 8),
              Expanded(child: Text(picked.done, style: AppText.subheadlineEmphasized.tint(context.colors.accentText))),
            ]),
          ),
      ],
    );
  }
}
