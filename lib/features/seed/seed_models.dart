import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/models.dart';
import '../../core/api/payments.dart';
import '../../core/i18n/i18n.dart';
import '../../core/storage/local_store.dart';

/// Mode d'ouverture de la page de paiement FineoPay.
///
/// Sur iOS, la semence (don volontaire à une église, qui ne débloque aucun contenu) se paie hors de
/// l'app, dans Safari, comme le demande la règle 3.2.2(iv) de l'App Store ; le retour dans l'app se fait
/// par le lien profond `eclesify://app/seed-return/<id>`. Ailleurs, navigateur intégré.
LaunchMode get seedPaymentLaunchMode =>
    defaultTargetPlatform == TargetPlatform.iOS ? LaunchMode.externalApplication : LaunchMode.inAppBrowserView;

/// Montant au format « 2 000 FCFA » (« 2,000 FCFA » en anglais).
String formatAmount(int amount, [String symbol = 'FCFA']) =>
    '${NumberFormat.decimalPattern(AppLanguage.intlLocale).format(amount).replaceAll(' ', ' ').replaceAll(' ', ' ')} $symbol';

/// Contexte d'une semence en cours : ce que le fidèle a choisi (le moyen de paiement se choisit chez FineoPay).
class SeedArgs {
  SeedArgs({required this.teaching, required this.amount, this.methodName = '', required this.symbol, this.message});
  final Teaching teaching;
  final int amount;
  final String methodName;
  final String symbol;
  final String? message;
}

/// Paramètres de l'écran d'attente : la semence créée (page de paiement déjà ouverte) et son contexte.
class SeedPendingArgs {
  SeedPendingArgs({required this.seed, this.args});
  final SeedInfo seed;
  final SeedArgs? args;
}

/// Semence gardée sur le téléphone (copie de « Mes semences » du serveur, lisible hors connexion).
class SeedRecord {
  SeedRecord({required this.reference, required this.title, required this.orgName, required this.seed, required this.amount, this.fee = 0, required this.symbol, required this.method, required this.at, required this.success});
  final String reference;
  final String title;
  final String orgName;
  final String seed;

  /// Total payé (prix + frais de service éventuels)
  final int amount;

  /// Part de frais de service dans le total (0 pour les anciens paiements)
  final int fee;
  final String symbol;
  final String method;
  final DateTime at;
  final bool success;

  Map<String, dynamic> toJson() => {
        'reference': reference, 'title': title, 'orgName': orgName, 'seed': seed, 'amount': amount, 'fee': fee,
        'symbol': symbol, 'method': method, 'at': at.toIso8601String(), 'success': success,
      };

  factory SeedRecord.fromJson(Map<String, dynamic> j) => SeedRecord(
        reference: j['reference'] as String,
        title: j['title'] as String,
        orgName: j['orgName'] as String,
        seed: j['seed'] as String,
        amount: j['amount'] as int,
        fee: (j['fee'] as int?) ?? 0,
        symbol: j['symbol'] as String,
        method: j['method'] as String,
        at: DateTime.parse(j['at'] as String),
        success: j['success'] as bool,
      );
}

/// Mois en cours (fuseau de l'appareil) : début inclus, début du mois suivant exclu.
(DateTime, DateTime) monthBounds(DateTime now) => (DateTime(now.year, now.month), DateTime(now.year, now.month + 1));

/// Semences du mois de [now] seulement.
List<SeedRecord> seedsOfMonth(List<SeedRecord> all, DateTime now) {
  final (from, to) = monthBounds(now);
  return [for (final s in all) if (!s.at.isBefore(from) && s.at.isBefore(to)) s];
}

class SeedsNotifier extends Notifier<List<SeedRecord>> {
  static const _key = 'eclesify.demoSeeds';
  @override
  List<SeedRecord> build() {
    final raw = ref.read(prefsProvider).getString(_key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).map((e) => SeedRecord.fromJson(e as Map<String, dynamic>)).toList();
  }

  void add(SeedRecord r) {
    state = [r, ...state];
    _save();
  }

  void _save() => ref.read(prefsProvider).setString(_key, jsonEncode(state.map((e) => e.toJson()).toList()));

  /// Remplace la copie locale par « Mes semences » du serveur (les paiements encore en attente sont omis).
  /// Hors connexion ou sans compte : la copie locale est conservée.
  Future<void> syncFromApi() async {
    try {
      final (from, to) = monthBounds(DateTime.now());
      final items = await ref.read(paymentGatewayProvider).mine(from: from, to: to);
      state = [
        for (final s in items.where((s) => !s.isPending))
          SeedRecord(
            reference: s.receiptNumber ?? s.reference,
            title: s.targetTitle,
            orgName: s.branchName == null ? s.orgName : '${s.orgName} · ${s.branchName}',
            seed: s.orgId,
            amount: s.paid,
            fee: s.serviceFee,
            symbol: s.symbol,
            method: 'FineoPay',
            at: s.paidAt ?? s.createdAt,
            success: s.isSuccess,
          ),
      ];
      _save();
    } catch (_) {
      // Conserve la copie locale
    }
  }
}

final seedsProvider = NotifierProvider<SeedsNotifier, List<SeedRecord>>(SeedsNotifier.new);
