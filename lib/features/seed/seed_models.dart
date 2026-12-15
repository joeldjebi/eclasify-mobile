import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/storage/local_store.dart';

/// Montant au format « 2 000 FCFA » (« 2,000 FCFA » en anglais).
String formatAmount(int amount, [String symbol = 'FCFA']) =>
    '${NumberFormat.decimalPattern(AppLanguage.intlLocale).format(amount).replaceAll(' ', ' ').replaceAll(' ', ' ')} $symbol';

class SeedArgs {
  SeedArgs({required this.teaching, required this.amount, required this.methodName, required this.symbol, this.message});
  final Teaching teaching;
  final int amount;
  final String methodName;
  final String symbol;
  final String? message;
}

/// Semence enregistrée sur le téléphone (mode démonstration, avant FineoPay).
class SeedRecord {
  SeedRecord({required this.reference, required this.title, required this.orgName, required this.seed, required this.amount, required this.symbol, required this.method, required this.at, required this.success});
  final String reference;
  final String title;
  final String orgName;
  final String seed;
  final int amount;
  final String symbol;
  final String method;
  final DateTime at;
  final bool success;

  Map<String, dynamic> toJson() => {
        'reference': reference, 'title': title, 'orgName': orgName, 'seed': seed, 'amount': amount,
        'symbol': symbol, 'method': method, 'at': at.toIso8601String(), 'success': success,
      };

  factory SeedRecord.fromJson(Map<String, dynamic> j) => SeedRecord(
        reference: j['reference'] as String,
        title: j['title'] as String,
        orgName: j['orgName'] as String,
        seed: j['seed'] as String,
        amount: j['amount'] as int,
        symbol: j['symbol'] as String,
        method: j['method'] as String,
        at: DateTime.parse(j['at'] as String),
        success: j['success'] as bool,
      );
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
    ref.read(prefsProvider).setString(_key, jsonEncode(state.map((e) => e.toJson()).toList()));
  }
}

final seedsProvider = NotifierProvider<SeedsNotifier, List<SeedRecord>>(SeedsNotifier.new);
