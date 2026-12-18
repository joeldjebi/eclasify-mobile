/// Agrégateur FineoPay « PSP » : moyens de paiement proposés dans l'app et instructions de validation.
/// Avec FineoPay « Lien » (ou une API plus ancienne), ces champs sont absents et rien ne change.
library;

const String providerFineoPsp = 'FINEOPAY_PSP';

/// Moyen de paiement (`channels` d'un devis) : code à renvoyer à la création, nom affiché, type.
class PayChannel {
  const PayChannel({required this.code, required this.name, required this.type});
  final String code;
  final String name;

  /// `mobile_money` ou `card`
  final String type;

  bool get isCard => type == 'card';

  factory PayChannel.fromJson(Map<String, dynamic> j) => PayChannel(
        code: '${j['code']}',
        name: (j['name'] as String?) ?? '${j['code']}',
        type: (j['type'] as String?) ?? 'mobile_money',
      );
}

/// Instruction à montrer au fidèle quand il n'y a pas de page de paiement : lien, code USSD, texte…
class ValidationItem {
  const ValidationItem({required this.method, required this.data});
  final String method;
  final String data;

  factory ValidationItem.fromJson(Map<String, dynamic> j) => ValidationItem(method: '${j['method'] ?? ''}', data: '${j['data'] ?? ''}');

  Map<String, dynamic> toJson() => {'method': method, 'data': data};
}

List<PayChannel> parseChannels(Object? raw) =>
    [for (final e in (raw as List? ?? const [])) if (e is Map<String, dynamic>) PayChannel.fromJson(e)];

List<ValidationItem> parseValidation(Object? raw) => [
      for (final e in (raw as List? ?? const []))
        if (e is Map<String, dynamic> && '${e['data'] ?? ''}'.trim().isNotEmpty) ValidationItem.fromJson(e),
    ];
