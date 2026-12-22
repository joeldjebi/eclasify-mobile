import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_client.dart';
import '../../core/api/catalog.dart';
import '../../core/api/models.dart';
import '../../core/api/pay_channels.dart';
import '../../core/api/payments.dart';
import '../../core/i18n/i18n.dart';
import '../../core/player/player_controller.dart';
import '../../ui/tokens.dart';
import '../../ui/motion.dart';
import '../../ui/widgets.dart';
import '../../ui/async_fade.dart';
import '../common/sheets.dart';
import '../payments/pay_widgets.dart';
import 'seed_models.dart';

final _teachingProvider = FutureProvider.family<Teaching, String>((ref, id) async {
  final playing = ref.read(playerProvider).teaching;
  if (playing?.id == id) return playing!;
  return ref.read(catalogProvider).teaching(id);
});

class SeedScreen extends ConsumerStatefulWidget {
  const SeedScreen({super.key, required this.teachingId, this.target});
  final String teachingId;

  /// Cible déjà connue (direct d'une église : voir liveSeedTarget), sans chargement.
  final Teaching? target;
  @override
  ConsumerState<SeedScreen> createState() => _SeedScreenState();
}

class _SeedScreenState extends ConsumerState<SeedScreen> {
  int? _amount;
  final _custom = TextEditingController();
  // Curseur affiché dans le montant tant qu'on ne l'a pas touché : on voit qu'il se modifie
  final _amountFocus = FocusNode();
  final _message = TextEditingController();
  bool _busy = false;
  bool _wordOpen = false;

  // Devis des frais de service : demandé après un court délai, jamais bloquant (échec = montant seul)
  SeedQuote? _quote;
  String? _quoteKey;
  String? _quotedKey;
  Timer? _quoteTimer;

  // FineoPay PSP : moyens de paiement du dernier devis et choix du fidèle (null avec FineoPay Lien)
  List<PayChannel>? _channels;
  String? _channel;
  String? _badChannel; // refusé par le devis : jamais représélectionné
  String? _payError;

  void _syncQuote(String? key, String branchId, int price) {
    if (key == _quoteKey) return;
    _quoteKey = key;
    _quoteTimer?.cancel();
    if (key == null) return;
    _quoteTimer = Timer(const Duration(milliseconds: 350), () async {
      SeedQuote? q;
      final asked = _channel;
      var badChannel = false;
      try {
        q = await ref.read(paymentGatewayProvider).quote(branchId: branchId, amount: price, channel: asked);
      } catch (e) {
        q = null;
        // Moyen de paiement refusé (inconnu) : on le retire, le fidèle en choisit un autre
        badChannel = asked != null && e is ApiException && e.status == 400;
      }
      if (!mounted || _quoteKey != key) return;
      setState(() {
        _quote = q;
        _quotedKey = key;
        if (q != null) {
          _channels = q.isPsp ? q.channels : null;
          if (_channels == null) {
            _channel = null;
          } else if (_channel == null || !_channels!.any((c) => c.code == _channel)) {
            // Présélection du dernier moyen utilisé, s'il est proposé : relance le devis avec ce canal
            final pre = preselectedChannel(ref, _channels!);
            _channel = pre == _badChannel ? null : pre;
          }
        } else if (badChannel) {
          _badChannel = _channel;
          _channel = null;
        }
      });
    });
  }

  @override
  void dispose() {
    _quoteTimer?.cancel();
    _custom.dispose();
    _amountFocus.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.target;
    final teaching = preset != null ? AsyncValue.data(preset) : ref.watch(_teachingProvider(widget.teachingId));
    final countries = ref.watch(countriesProvider);
    return Scaffold(
      // Feuille blanche (claire) : les champs et les montants, sur fond gris, s'en détachent
      backgroundColor: context.colors.sheetBackground,
      body: SafeArea(
        child: teaching.whenFade(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(error: e),
          data: (t) => countries.whenFade(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(error: e),
            data: (list) => _form(context, t, seedCountryFor(list, t)),
          ),
        ),
      ),
    );
  }

  Widget _form(BuildContext context, Teaching t, Country c) {
    final colors = context.colors;
    final l10n = context.l10n;
    // Seuls les montants compris dans les limites du pays (fixées par le Super Admin) sont proposés
    final inRange = (c.suggestedAmounts.isEmpty ? [500, 1000, 2000, 5000] : c.suggestedAmounts).where((a) => a >= c.minAmount && a <= c.maxAmount).toList();
    final amounts = (inRange.isEmpty ? [c.minAmount] : inRange).take(4).toList();
    if (_amount == null) {
      _amount = amounts.length > 2 ? amounts[2] : amounts.first;
      _custom.text = _grouped(_amount!);
    }
    final total = int.tryParse(_custom.text.replaceAll(RegExp(r'\D'), '')) ?? 0;
    final inBounds = total >= c.minAmount && total <= c.maxAmount;
    final valid = inBounds && !_busy;
    _syncQuote(inBounds && t.branchId.isNotEmpty ? '${t.branchId}:$total:${_channel ?? ''}' : null, t.branchId, total);
    final quote = _quote != null && _quote!.price == total && _quoteKey != null && _quotedKey == _quoteKey ? _quote : null;
    final channels = _channels;
    final needChannel = channels != null && _channel == null;
    final payTotal = quote?.total ?? total;
    final outOfRange = _custom.text.isNotEmpty && !inBounds;
    final church = t.branchName.isEmpty ? t.org.name : '${t.org.name} · ${t.branchName}';

    // Une seule ligne sous le montant : frais, ou limites si le montant en sort
    final String? hint = outOfRange
        ? l10n.seedAmountRange(formatAmount(c.minAmount, c.currencySymbol), formatAmount(c.maxAmount, c.currencySymbol))
        : quote == null
        ? null
        : quote.payerPaysFee
        ? l10n.seedFeeLine(formatAmount(quote.serviceFee, c.currencySymbol))
        : quote.churchPaysFee
        ? l10n.seedFeeByChurch
        : quote.providerFeesPaidByPayer
        ? l10n.seedProviderFeeNote
        : null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
          child: Column(
            children: [
              Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(color: colors.opaqueSeparator, borderRadius: BorderRadius.circular(AppRadius.pill)),
              ),
              Row(
                children: [
                  const SizedBox(width: 32),
                  Expanded(
                    child: Text(
                      t.id.startsWith('live-') ? l10n.seedDuringLive : l10n.seedForMessage,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.headline,
                    ),
                  ),
                  RoundIconButton(
                    icon: CupertinoIcons.xmark,
                    label: l10n.commonClose,
                    size: 32,
                    iconSize: 14,
                    background: colors.fill,
                    onPressed: () => context.pop(),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.xl, AppSpace.xl, AppSpace.xl),
            children: [
              // Ce que l'on soutient : la couverture du message, son titre et l'église
              Center(
                child: Cover(seed: t.id, imageUrl: t.coverUrl, size: 96, radius: AppRadius.lg, label: null),
              ),
              const SizedBox(height: AppSpace.md),
              Text(
                t.title,
                key: const ValueKey('seed-target'),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.headline.copyWith(height: 1.3),
              ),
              const SizedBox(height: AppSpace.xxs),
              Text(church, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.footnote.tint(colors.secondaryLabel)),
              const SizedBox(height: AppSpace.xxl),
              // Le montant, en grand : se choisit ci-dessous ou se tape directement
              // Réduit plutôt que coupé : grands montants, petits écrans, grand texte
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    IntrinsicWidth(
                      child: CupertinoTextField(
                        key: const ValueKey('seed-amount'),
                        controller: _custom,
                        focusNode: _amountFocus,
                        placeholder: '0',
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, _GroupedDigits(_grouped)],
                        onChanged: (_) => setState(() {}),
                        textAlign: TextAlign.center,
                        padding: EdgeInsets.zero,
                        cursorColor: colors.accent,
                        style: _amountStyle.tint(outOfRange ? colors.danger : colors.label).tabular,
                        placeholderStyle: _amountStyle.tint(colors.tertiaryLabel),
                        decoration: null,
                      ),
                    ),
                    // Pas encore touché : curseur qui clignote (un appui ouvre le clavier)
                    ListenableBuilder(
                      listenable: _amountFocus,
                      builder: (context, _) => _amountFocus.hasFocus
                          ? const SizedBox.shrink()
                          : GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _amountFocus.requestFocus,
                              child: _IdleCaret(color: colors.accent, height: _amountStyle.fontSize!),
                            ),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Text(c.currencySymbol, style: AppText.title2.tint(colors.secondaryLabel)),
                  ],
                ),
              ),
              // Hauteur d'une ligne réservée (rien ne bouge quand le texte apparaît) ; une phrase
              // plus longue (frais de l'opérateur, grand texte) passe sur deux lignes au lieu d'être coupée
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 22),
                child: hint == null
                    ? null
                    : Text(
                        hint,
                        key: outOfRange ? const ValueKey('seed-range-error') : const ValueKey('seed-quote'),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.footnote.tint(outOfRange ? colors.danger : colors.secondaryLabel).tabular,
                      ),
              ),
              const SizedBox(height: AppSpace.md),
              Row(
                children: [
                  for (final (i, a) in amounts.indexed) ...[
                    if (i > 0) const SizedBox(width: AppSpace.xs),
                    Expanded(
                      child: _Choice(
                        key: ValueKey('seed-amount-$a'),
                        selected: total == a,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          FocusScope.of(context).unfocus();
                          setState(() {
                            _amount = a;
                            _custom.text = _grouped(a);
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _grouped(a),
                              maxLines: 1,
                              style: (total == a ? AppText.subheadlineEmphasized.tint(colors.onAccent) : AppText.subheadlineEmphasized).tabular,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (channels != null) ...[
                const SizedBox(height: AppSpace.xxl),
                ChannelPicker(
                  channels: channels,
                  selected: _channel,
                  enabled: !_busy,
                  onSelect: (code) => setState(() {
                    _channel = code;
                    _payError = null;
                  }),
                ),
              ],
              const SizedBox(height: AppSpace.xl),
              // Le mot au prédicateur : replié tant qu'on ne le demande pas
              AnimatedSize(
                duration: AppMotion.fade(context, AppMotion.fast),
                alignment: Alignment.topCenter,
                child: _wordOpen
                    ? CupertinoTextField(
                        key: const ValueKey('seed-message'),
                        controller: _message,
                        autofocus: true,
                        placeholder: l10n.seedMessagePlaceholder,
                        maxLength: 200,
                        minLines: 2,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: 14),
                        style: AppText.subheadline,
                        placeholderStyle: AppText.subheadline.tint(colors.tertiaryLabel),
                        decoration: BoxDecoration(color: colors.fill, borderRadius: BorderRadius.circular(AppRadius.md)),
                      )
                    : Center(
                        child: CupertinoButton(
                          key: const ValueKey('seed-add-word'),
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                          minimumSize: Size.zero,
                          onPressed: () => setState(() => _wordOpen = true),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(CupertinoIcons.text_bubble, size: AppIconSize.md, color: colors.accentText),
                              const SizedBox(width: AppSpace.xs),
                              Flexible(
                                child: Text(l10n.seedAddWord, maxLines: 2, textAlign: TextAlign.center, style: AppText.subheadline.tint(colors.accentText)),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
        // Barre de paiement fixe : toujours visible
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_payError != null) ...[
                Text(
                  _payError!,
                  key: const ValueKey('pay-error'),
                  textAlign: TextAlign.center,
                  style: AppText.footnote.tint(colors.danger).copyWith(height: 1.4),
                ),
                const SizedBox(height: AppSpace.xs),
              ] else if (needChannel && inBounds) ...[
                Text(
                  l10n.payChooseMethod,
                  key: const ValueKey('pay-choose-hint'),
                  textAlign: TextAlign.center,
                  style: AppText.footnote.tint(colors.secondaryLabel),
                ),
                const SizedBox(height: AppSpace.xs),
              ],
              PrimaryButton(
                icon: CupertinoIcons.heart_fill,
                label: l10n.seedSowAmount(formatAmount(payTotal, c.currencySymbol)),
                loading: _busy,
                onPressed: !valid || needChannel ? null : () => _sow(context, t, c, total),
              ),
              const SizedBox(height: AppSpace.xs),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(CupertinoIcons.lock_fill, size: AppIconSize.xs, color: colors.tertiaryLabel),
                  const SizedBox(width: AppSpace.xxs),
                  Flexible(
                    child: Text(l10n.seedSecureNote, key: const ValueKey('seed-secure'), style: AppText.caption1.tint(colors.tertiaryLabel)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Crée la semence côté API, ouvre la page de paiement FineoPay (Safari sur iOS, navigateur intégré ailleurs), puis
  /// attend la confirmation (écran d'attente, ou lien profond eclesify://app/seed-return/ID au retour).
  Future<void> _sow(BuildContext context, Teaching t, Country c, int total) async {
    if (!await requireLogin(context, ref, reason: context.l10n.seedLoginReason)) return;
    if (!context.mounted) return;
    final message = _message.text.trim().isEmpty ? null : _message.text.trim();
    final unavailable = context.l10n.seedPaymentUnavailable;
    final router = GoRouter.of(context);
    final channel = _channel;
    setState(() {
      _busy = true;
      _payError = null;
    });
    try {
      final seed = await ref.read(paymentGatewayProvider).create(SeedRequest.forTarget(t.id, amount: total, message: message, channel: channel));
      final url = seed.paymentUrl == null ? null : Uri.tryParse(seed.paymentUrl!);
      // Ni page de paiement ni instructions : rien à montrer au fidèle
      if (url == null && seed.validationData.isEmpty) throw ApiException(unavailable);
      if (!mounted) return;
      if (channel != null) saveLastPayChannel(ref, channel);
      final args = SeedArgs(teaching: t, amount: total, symbol: c.currencySymbol, message: message);
      // Le fidèle paie chez FineoPay (ou suit les instructions) ; l'écran d'attente interroge le statut en continu
      router.pushReplacement(
        '/seed-pending',
        extra: SeedPendingArgs(seed: seed, args: args),
      );
      if (url != null) await launchUrl(url, mode: seedPaymentLaunchMode);
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : unavailable;
      setState(() {
        _busy = false;
        _payError = channel != null ? msg : null;
      });
      // ignore: use_build_context_synchronously
      showToast(context, msg);
    }
  }
}

/// Montant en grand, au centre de la feuille.
/// Curseur dessiné après le montant quand le champ n'a pas le focus : clignote comme celui
/// d'iOS pendant une dizaine de secondes puis reste affiché (fixe si les animations sont réduites).
class _IdleCaret extends StatefulWidget {
  const _IdleCaret({required this.color, required this.height});
  final Color color;
  final double height;

  @override
  State<_IdleCaret> createState() => _IdleCaretState();
}

class _IdleCaretState extends State<_IdleCaret> {
  static const _blinks = 20;
  bool _on = true;
  int _ticks = 0;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    _timer = null;
    if (AppMotion.reduced(context) || _ticks >= _blinks) {
      _on = true;
      return;
    }
    _timer = Timer.periodic(const Duration(milliseconds: 530), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        _ticks++;
        _on = _ticks >= _blinks || !_on;
      });
      if (_ticks >= _blinks) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Opacity(
        opacity: _on ? 1 : 0,
        child: SizedBox(
          width: 3,
          height: widget.height * 0.9,
          child: DecoratedBox(decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(2))),
        ),
      ),
    ),
  );
}

const _amountStyle = TextStyle(fontSize: 52, fontWeight: FontWeight.w700, letterSpacing: -1.2, height: 1.1);

/// « 10000 » → « 10 000 » (« 10,000 » en anglais), espaces insécables.
String _grouped(int v) => formatAmount(v, '').trim();

/// Groupe les milliers pendant la saisie ; le curseur reste en fin de nombre.
class _GroupedDigits extends TextInputFormatter {
  const _GroupedDigits(this.format);
  final String Function(int) format;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final text = format(int.parse(digits.length > 9 ? digits.substring(0, 9) : digits));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.selected, required this.onTap, required this.child});
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.fade(context, AppMotion.fast),
        alignment: Alignment.center,
        height: 44,
        decoration: BoxDecoration(color: selected ? context.colors.accent : context.colors.fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: child,
      ),
    ),
  );
}

/// Pays de l'église qui reçoit le don (montants proposés, limites, devise) ; à défaut, le premier.
Country seedCountryFor(List<Country> countries, Teaching t) {
  final name = t.org.countryName;
  return countries.where((c) => name != null && c.name == name).firstOrNull ?? countries.first;
}
