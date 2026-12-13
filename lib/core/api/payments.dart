import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Demande de semence (montant, moyen de paiement, enseignement et église bénéficiaire).
class SeedRequest {
  SeedRequest({required this.teachingId, required this.amount, required this.methodCode, this.message});
  final String teachingId;
  final int amount;
  final String methodCode;
  final String? message;
}

/// Paiement des semences.
///
/// Sur iOS, la règle 3.2.1(vi) d'Apple impose que le don se fasse hors de l'app : quand l'API
/// fournira une page de paiement (FineoPay), l'app l'ouvrira dans Safari (SFSafariViewController)
/// au bénéfice de l'église. En attendant, [checkoutUrl] renvoie null et l'app garde le parcours
/// actuel (attente simulée de la validation Mobile Money).
class PaymentGateway {
  /// Lien de la page de paiement sécurisée, ou null tant que l'intégration n'existe pas.
  // TODO(FineoPay): appeler la route de création de paiement de l'API quand elle existera
  // (ne pas l'inventer ici) et renvoyer l'URL de paiement qu'elle fournit.
  Future<Uri?> checkoutUrl(SeedRequest request) async => null;
}

final paymentGatewayProvider = Provider((_) => PaymentGateway());
