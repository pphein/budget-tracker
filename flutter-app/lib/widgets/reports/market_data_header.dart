import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/settings_provider.dart';
import 'market_data_cards.dart';

/// Gold/exchange-rate bars and charts + currency converter, rendered above
/// `SummaryCards` on every tab — matches web, which renders this exact block
/// (App.js:971-1001) once, unconditionally of `activeTab`. Each piece is
/// independently gated by its own settings toggle, same as web.
class MarketDataHeader extends ConsumerWidget {
  const MarketDataHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flags = ref.watch(featureFlagsProvider).valueOrNull;
    final showGoldBar = ref.watch(showGoldBarProvider).valueOrNull ?? true;
    final showExchangeBar = ref.watch(showExchangeBarProvider).valueOrNull ?? true;

    final widgets = <Widget>[
      if (showGoldBar) const GoldPriceBarW(),
      if (showExchangeBar) const ExchangeRateBarW(),
      if (flags?.goldPrice ?? false) const GoldPriceChartW(),
      if (flags?.exchangeRate ?? false) const ExchangeRateChartW(),
      if (flags?.oilPrice ?? false) const OilPriceChartW(),
      if (flags?.currencyConverter ?? false) const CurrencyConverterCard(),
    ];
    if (widgets.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final w in widgets) ...[w, const SizedBox(height: 8)],
        ],
      ),
    );
  }
}
