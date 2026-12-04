import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/external_url.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../l10n/l10n.dart';
import '../data/credit_store.dart';
import '../data/settings_repository.dart';
import '../logic/credit_packages.dart';
import 'credit_history_sheet.dart';

/// Teklif hakki: bakiye + hak paketleri. Satin alma yalniz Android'de ve
/// yalniz owner (Google Play); hak API'de dogrulanip yazilir
/// (`POST /credits/play/verify`). Web'de Play Store linki gosterilir.
class CreditsPage extends StatefulWidget {
  const CreditsPage(
      {super.key, this.store, this.repository, this.isWeb, this.isAndroid});

  /// Testler icin; verilmezse Android'de [PlayCreditStore].
  final CreditStore? store;
  final SettingsRepository? repository;
  final bool? isWeb;
  final bool? isAndroid;

  @override
  State<CreditsPage> createState() => _CreditsPageState();
}

class _CreditsPageState extends State<CreditsPage> {
  late final SettingsRepository _repo =
      widget.repository ?? SettingsRepository();
  late final bool _isWeb = widget.isWeb ?? kIsWeb;
  late final bool _isAndroid = widget.isAndroid ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);
  CreditStore? _store;
  StreamSubscription<List<StorePurchase>>? _sub;

  CreditCatalog? _catalog;
  int _balance = 0;
  String _companyId = ''; // Play obfuscatedAccountId (API dogrular)
  bool _loading = true;
  String? _error;
  bool _storeReady = false;
  bool _pending = false;
  String? _busyProduct; // satin alma ekrani acik / dogrulaniyor
  final Set<String> _verifying = {}; // ayni token iki kez islenmesin

  @override
  void initState() {
    super.initState();
    if (!_isWeb && _isAndroid) {
      _store = widget.store ?? PlayCreditStore();
      _sub = _store!.purchases.listen(_onPurchases);
    }
    _load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([_repo.creditPackages(), _repo.me()]);
      var catalog = results[0] as CreditCatalog;
      final me = results[1] as Map<String, dynamic>;
      var ready = false;
      final store = _store;
      if (store != null && catalog.billingEnabled && catalog.canPurchase) {
        try {
          if (await store.available()) {
            final prices = await store
                .prices({for (final p in catalog.packages) p.productId});
            catalog = catalog.withStorePrices(prices);
            ready = prices.isNotEmpty;
            // Dogrulanmamis eski satin almalar (uygulama kapanmis vb.) akisa gelir.
            unawaited(store.restore());
          }
        } catch (e) {
          debugPrint('[credits] Play hazir degil: $e');
          ready = false;
        }
      }
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _balance = (me['credits'] as num?)?.toInt() ?? 0;
        _companyId = '${(me['company'] as Map?)?['id'] ?? ''}';
        _storeReady = ready;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = apiErrorMessage(e);
      setState(() {
        _loading = false;
        if (_catalog == null) _error = msg;
      });
      if (_catalog != null) _snack(msg);
    }
  }

  void _snack(String m) => ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text(m)));

  Future<void> _buy(CreditPackage pkg) async {
    final store = _store;
    if (store == null || _busyProduct != null) return;
    setState(() => _busyProduct = pkg.productId);
    try {
      final started = await store.buy(pkg.productId, _companyId);
      if (!started && mounted) {
        setState(() => _busyProduct = null);
        _snack(context.l10n.settingsCreditsUnavailable);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyProduct = null);
      _snack(context.l10n.settingsCreditsPurchaseFailed('$e'));
    }
  }

  Future<void> _onPurchases(List<StorePurchase> list) async {
    for (final p in list) {
      switch (p.state) {
        case StorePurchaseState.pending:
          if (mounted) {
            setState(() {
              _pending = true;
              _busyProduct = null;
            });
          }
        case StorePurchaseState.canceled:
          await _store?.complete(p);
          if (mounted) setState(() => _busyProduct = null);
        case StorePurchaseState.error:
          await _store?.complete(p);
          if (!mounted) return;
          setState(() => _busyProduct = null);
          _snack(context.l10n.settingsCreditsPurchaseFailed(p.error ?? ''));
        case StorePurchaseState.purchased:
          await _verify(p);
      }
    }
  }

  Future<void> _verify(StorePurchase p) async {
    if (p.token.isEmpty || !_verifying.add(p.token)) return;
    if (mounted) setState(() => _busyProduct = p.productId);
    try {
      final r = await _repo.verifyPlayPurchase(p.productId, p.token);
      if (shouldCompletePurchase(result: r)) await _store?.complete(p);
      if (!mounted) return;
      setState(() {
        _pending = r.pending;
        if (!r.pending) _balance = r.balance;
      });
      if (r.granted) _snack(context.l10n.settingsCreditsGranted(r.credits));
    } catch (e) {
      final status = e is DioException ? e.response?.statusCode : null;
      if (shouldCompletePurchase(errorStatus: status)) {
        await _store?.complete(p);
      }
      if (!mounted) return;
      final msg = apiErrorMessage(e);
      _snack(shouldCompletePurchase(errorStatus: status)
          ? context.l10n.settingsCreditsPurchaseFailed(msg)
          : context.l10n.settingsCreditsVerifyRetry(msg));
    } finally {
      _verifying.remove(p.token);
      if (mounted) setState(() => _busyProduct = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _catalog == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 80, 24, 116),
            children: [HanioError(message: _error, onRetry: _load)],
          ),
        ),
      );
    }
    final catalog = _catalog!;
    final mode = creditBuyMode(
        catalog: catalog,
        isWeb: _isWeb,
        isAndroid: _isAndroid,
        storeReady: _storeReady);
    final base = catalog.smallest;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => _load(silent: true),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: HanioBody(children: [
              _balanceCard(),
              if (_pending) _notice(context.l10n.settingsCreditsPending),
              if (mode != CreditBuyMode.buy) _modeNotice(mode, catalog),
              HanioSectionLabel(context.l10n.settingsCreditsPackages),
              for (final pkg in catalog.packages)
                _packageCard(pkg, base, mode == CreditBuyMode.buy),
              if (mode == CreditBuyMode.buy)
                Text(context.l10n.settingsCreditsPaymentNote,
                    style: context.type.caption
                        .copyWith(color: context.palette.ink3)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _balanceCard() {
    final p = context.palette;
    return HanioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.confirmation_number_outlined,
              color: _balance > 0 ? p.primary : p.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(context.l10n.settingsCreditsBalance(_balance),
                style: context.type.title
                    .copyWith(color: _balance > 0 ? p.onSurface : p.danger)),
          ),
        ]),
        const SizedBox(height: 8),
        Text(context.l10n.settingsCreditsHowItWorks,
            style: context.type.bodySm.copyWith(color: p.ink3, height: 1.4)),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => showCreditHistory(context, balance: _balance)
              .then((_) => _load(silent: true)),
          icon: const Icon(Icons.history, size: 18),
          label: Text(context.l10n.settingsCreditsHistory),
        ),
      ]),
    );
  }

  Widget _notice(String text, {Widget? action}) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: p.primaryTint, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, size: 20, color: p.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: context.type.bodySm
                    .copyWith(color: p.onSurface, height: 1.45)),
          ),
        ]),
        if (action != null) ...[const SizedBox(height: 8), action],
      ]),
    );
  }

  Widget _modeNotice(CreditBuyMode mode, CreditCatalog catalog) {
    final l = context.l10n;
    switch (mode) {
      case CreditBuyMode.web:
        return _notice(l.settingsCreditsWebInfo,
            action: catalog.storeUrl.isEmpty
                ? null
                : HanioButton(l.settingsCreditsOpenPlay,
                    icon: Icons.shop_outlined,
                    onPressed: () => openExternalUrl(catalog.storeUrl)));
      case CreditBuyMode.notOwner:
        return _notice(l.settingsCreditsOwnerOnly);
      case CreditBuyMode.unavailable:
        return _notice(l.settingsCreditsUnavailable);
      case CreditBuyMode.buy:
        return const SizedBox.shrink();
    }
  }

  Widget _packageCard(CreditPackage pkg, CreditPackage? base, bool canBuy) {
    final p = context.palette;
    final l = context.l10n;
    final v = creditPriceView(pkg, base);
    final unit =
        v.unitPrice == null ? '' : money(v.unitPrice, currency: v.currency);
    final caption = v.showsComparison
        ? l.settingsCreditsCompare(
            v.baseCredits!, likSuffixHarmony(v.baseCredits!), unit)
        : unit.isEmpty
            ? ''
            : l.settingsCreditsUnitPrice(unit);
    return HanioCard(
      child: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(l.settingsCreditsPackageName(pkg.credits),
                      style: context.type.title),
                  if (pkg.highlight)
                    HanioChip(l.settingsCreditsRecommended,
                        tone: HanioTone.amber),
                ]),
            const SizedBox(height: 4),
            Wrap(
                spacing: 8,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  if (v.reference != null)
                    Text(money(v.reference, currency: v.currency),
                        style: context.type.bodySm.copyWith(
                            color: p.ink3,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: p.ink3)),
                  Text(money(v.price, currency: v.currency),
                      style: context.type.headline
                          .copyWith(fontWeight: FontWeight.w700)),
                ]),
            if (caption.isNotEmpty)
              Text(caption,
                  style: context.type.caption.copyWith(color: p.ink3)),
          ]),
        ),
        if (canBuy) ...[
          const SizedBox(width: 12),
          HanioButton(
            l.settingsCreditsBuy,
            loading: _busyProduct == pkg.productId,
            onPressed: _busyProduct == null ? () => _buy(pkg) : null,
          ),
        ],
      ]),
    );
  }
}
