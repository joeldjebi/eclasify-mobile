import 'package:flutter/cupertino.dart';

import '../../core/i18n/i18n.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets.dart';
import '../common/sheets.dart';

/// Écran d'explication à la marque avant la demande d'autorisation du téléphone.
/// Renvoie true si le fidèle accepte.
Future<bool?> showPushPrimingSheet(BuildContext context) => showAppSheet<bool>(
      context,
      Builder(
        builder: (sheet) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: sheet.colors.accentSoft, borderRadius: BorderRadius.circular(AppRadius.lg)),
            child: Icon(CupertinoIcons.bell_fill, color: sheet.colors.accentText, size: 28),
          ),
          const SizedBox(height: 16),
          Text(sheet.l10n.pushPromptTitle, style: AppText.title2),
          const SizedBox(height: 8),
          Text(
            sheet.l10n.pushPromptBody,
            style: AppText.subheadline.tint(sheet.colors.secondaryLabel).copyWith(height: 1.5),
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: sheet.l10n.pushPromptAllow, onPressed: () => Navigator.of(sheet).pop(true)),
          Center(
            child: CupertinoButton(
              onPressed: () => Navigator.of(sheet).pop(false),
              child: Text(sheet.l10n.sheetLater, style: AppText.subheadlineEmphasized.tint(sheet.colors.secondaryLabel)),
            ),
          ),
        ]),
      ),
    );
