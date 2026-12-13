/// Code envoyé par SMS : numéro (format international), délai avant de pouvoir en redemander un,
/// nombre de chiffres du code (4 ou 6, fixé par le serveur).
class CodeSent {
  CodeSent({required this.phone, required this.retryAfterSec, this.codeLength = 4, DateTime? sentAt})
      : resendAt = (sentAt ?? DateTime.now()).add(Duration(seconds: retryAfterSec));

  factory CodeSent.fromJson(Map<String, dynamic> j) => CodeSent(
        phone: j['phone'] as String,
        retryAfterSec: (j['retryAfterSec'] as num?)?.toInt() ?? 60,
        codeLength: (j['codeLength'] as num?)?.toInt() ?? 4,
      );

  final String phone;
  final int retryAfterSec;
  final int codeLength;

  /// Moment à partir duquel « Renvoyer le code » redevient possible.
  final DateTime resendAt;
}

/// Motif de suppression (facultatif) : code envoyé à l'API et libellé affiché.
enum DeletionReason {
  notUseful('NOT_USEFUL', 'Je n’utilise plus l’application'),
  privacy('PRIVACY', 'Je m’inquiète pour mes données'),
  notifications('TOO_MANY_NOTIFICATIONS', 'Trop de notifications'),
  otherAccount('OTHER_ACCOUNT', 'J’ai un autre compte'),
  technical('TECHNICAL_ISSUES', 'L’application ne fonctionne pas bien'),
  other('OTHER', 'Autre raison');

  const DeletionReason(this.code, this.label);
  final String code;
  final String label;
}

/// Étape 1 de la suppression : comment confirmer (code SMS ou mot de passe).
class DeletionChallenge {
  DeletionChallenge({required this.method, this.code, this.graceDays = 30, this.passwordAllowed = false});

  factory DeletionChallenge.fromJson(Map<String, dynamic> j) => DeletionChallenge(
        method: j['method'] as String,
        code: j['phone'] == null ? null : CodeSent.fromJson(j),
        graceDays: (j['graceDays'] as num?)?.toInt() ?? 30,
        passwordAllowed: j['passwordAllowed'] == true,
      );

  /// « code » (SMS) ou « password »
  final String method;
  final CodeSent? code;
  final int graceDays;
  final bool passwordAllowed;
  bool get bySms => method == 'code';
}

/// Résultat de la suppression : programmée (avec sa date) ou effectuée.
class DeletionResult {
  DeletionResult({required this.deleted, this.scheduledAt});
  factory DeletionResult.fromJson(Map<String, dynamic> j) => DeletionResult(
        deleted: j['status'] == 'deleted',
        scheduledAt: DateTime.tryParse(j['deletionScheduledAt'] as String? ?? '')?.toLocal(),
      );
  final bool deleted;
  final DateTime? scheduledAt;
}
