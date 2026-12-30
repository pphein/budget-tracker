import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../providers/settings_provider.dart';
import '../../utils/exchange_rate.dart';
import '../../utils/gold_price.dart';
import '../../utils/oil_price.dart';
import 'insight_cards.dart';
import 'report_i18n.dart';
import 'report_utils.dart';

const _rangeOptions = [3, 6, 12];

Widget _rangeSelector(BuildContext context, int value, Color activeColor, ValueChanged<int> onChanged) {
  return Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: _rangeOptions.map((r) {
        final selected = r == value;
        return InkWell(
          onTap: () => onChanged(r),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: selected ? activeColor : Colors.transparent,
            child: Text('${r}M',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        );
      }).toList(),
    ),
  );
}

Widget _miniLineChart({
  required List<double?> values,
  required List<String> labels,
  required Color color,
}) {
  final present = [for (final v in values) ?v];
  if (present.isEmpty) return const SizedBox.shrink();
  final minY = present.reduce((a, b) => a < b ? a : b);
  final maxY = present.reduce((a, b) => a > b ? a : b);
  final pad = (maxY - minY).abs() * 0.08 + 0.0001;

  return LineChart(
    LineChartData(
      minY: minY - pad,
      maxY: maxY + pad,
      gridData: const FlGridData(drawVerticalLine: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 44,
            getTitlesWidget: (v, meta) => Text(fmtAmt(v), style: const TextStyle(fontSize: 9)),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: (labels.length / 6).ceilToDouble().clamp(1, 100),
            getTitlesWidget: (v, meta) {
              final i = v.round();
              if (i < 0 || i >= labels.length) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(labels[i], style: const TextStyle(fontSize: 9)),
              );
            },
          ),
        ),
      ),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipItems: (spots) =>
              spots.map((s) => LineTooltipItem(s.y.toStringAsFixed(2), const TextStyle(fontSize: 11, color: Colors.white))).toList(),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: [
            for (var i = 0; i < values.length; i++)
              if (values[i] != null) FlSpot(i.toDouble(), values[i]!),
          ],
          isCurved: true,
          color: color,
          barWidth: 2.5,
          dotData: const FlDotData(show: true),
          belowBarData: BarAreaData(show: true, color: color.withValues(alpha: 0.12)),
        ),
      ],
    ),
  );
}

/// Multi-series variant of [_miniLineChart] — one [LineChartBarData] per
/// entry in [series] (key = series id, value = its per-month values, same
/// length/index alignment as [labels]). Used where web shows more than one
/// line at once (Exchange Rate chart's multi-currency compare, Oil chart's
/// multi-fuel compare).
Widget _multiLineChart({
  required Map<String, List<double?>> series,
  required Map<String, Color> colors,
  required List<String> labels,
  required String Function(String seriesKey, double value) tooltipLabel,
}) {
  final allPresent = series.values.expand((v) => v).whereType<double>().toList();
  if (allPresent.isEmpty) return const SizedBox.shrink();
  final minY = allPresent.reduce((a, b) => a < b ? a : b);
  final maxY = allPresent.reduce((a, b) => a > b ? a : b);
  final pad = (maxY - minY).abs() * 0.08 + 0.0001;

  return LineChart(
    LineChartData(
      minY: minY - pad,
      maxY: maxY + pad,
      gridData: const FlGridData(drawVerticalLine: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 44,
            getTitlesWidget: (v, meta) => Text(fmtAmt(v), style: const TextStyle(fontSize: 9)),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: (labels.length / 6).ceilToDouble().clamp(1, 100),
            getTitlesWidget: (v, meta) {
              final i = v.round();
              if (i < 0 || i >= labels.length) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(labels[i], style: const TextStyle(fontSize: 9)),
              );
            },
          ),
        ),
      ),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipItems: (spots) => spots.map((s) {
            final key = series.keys.elementAt(s.barIndex);
            return LineTooltipItem(
              tooltipLabel(key, s.y),
              const TextStyle(fontSize: 11, color: Colors.white),
            );
          }).toList(),
        ),
      ),
      lineBarsData: [
        for (final entry in series.entries)
          LineChartBarData(
            spots: [
              for (var i = 0; i < entry.value.length; i++)
                if (entry.value[i] != null) FlSpot(i.toDouble(), entry.value[i]!),
            ],
            isCurved: true,
            color: colors[entry.key],
            barWidth: 2.5,
            dotData: const FlDotData(show: true),
          ),
      ],
    ),
  );
}

// ───────────────────────── Gold price bar ─────────────────────────

class GoldPriceBarW extends ConsumerStatefulWidget {
  const GoldPriceBarW({super.key});

  @override
  ConsumerState<GoldPriceBarW> createState() => _GoldPriceBarWState();
}

class _GoldPriceBarWState extends ConsumerState<GoldPriceBarW> {
  GoldPrice? _price;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final apiKey = await ref.read(goldApiKeyProvider.future);
    if (apiKey == null || apiKey.isEmpty) {
      if (mounted) setState(() => _loaded = true);
      return;
    }
    final price = await fetchWorldGoldPrice(apiKey);
    if (mounted) {
      setState(() {
        _price = price;
        _loaded = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _price == null) return const SizedBox.shrink();
    final dateLabel = '${kMonthAbbrev[_price!.updatedAt.month - 1]} ${_price!.updatedAt.day}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.12),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(rt(ref, 'world'),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.amber.shade800)),
                const SizedBox(width: 4),
                Text('\$${fmtAmt(_price!.worldPricePerOz)}',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.amber.shade900)),
                Text(' /oz', style: TextStyle(fontSize: 11, color: Colors.amber.shade800)),
              ],
            ),
          ),
          Text(dateLabel, style: TextStyle(fontSize: 11, color: Colors.amber.shade700)),
        ],
      ),
    );
  }
}

// ───────────────────────── Gold price chart ─────────────────────────

class GoldPriceChartW extends ConsumerStatefulWidget {
  const GoldPriceChartW({super.key});

  @override
  ConsumerState<GoldPriceChartW> createState() => _GoldPriceChartWState();
}

class _GoldPriceChartWState extends ConsumerState<GoldPriceChartW> {
  int _range = 6;
  bool _loading = false;
  String? _error;
  List<double?> _values = [];
  List<String> _labels = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final apiKey = await ref.read(goldApiKeyProvider.future);
    if (apiKey == null || apiKey.isEmpty) {
      if (!mounted) return;
      setState(() {
        _error = rt(ref, 'needGoldApiKey');
        _loading = false;
      });
      return;
    }
    final months = pastMonthKeys(_range);
    final values = <double?>[];
    for (final m in months) {
      values.add(await fetchHistoricalGoldPrice(apiKey, m));
    }
    if (!mounted) return;
    setState(() {
      _values = values;
      _labels = [for (final m in months) kMonthAbbrev[int.parse(m.split('-')[1]) - 1]];
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final present = _values.whereType<double>().toList();
    return InsightCard(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            Text('🪙 ${rt(ref, 'goldPriceTitle')}',
                style: TextStyle(fontWeight: FontWeight.w600, color: Colors.amber.shade800)),
            if (_loading) ...[
              const SizedBox(width: 6),
              const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ]),
          _rangeSelector(context, _range, Colors.amber.shade700, (r) {
            setState(() => _range = r);
            _load();
          }),
        ],
      ),
      child: _error != null
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(_error!, style: Theme.of(context).textTheme.labelSmall, textAlign: TextAlign.center),
            )
          : present.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(_loading ? rt(ref, 'loading') : rt(ref, 'noData'),
                      style: Theme.of(context).textTheme.labelSmall, textAlign: TextAlign.center),
                )
              : Column(
                  children: [
                    SizedBox(
                      height: 160,
                      child: _miniLineChart(values: _values, labels: _labels, color: Colors.amber.shade700),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${rt(ref, 'low')}: \$${fmtAmt(present.reduce((a, b) => a < b ? a : b))}',
                            style: Theme.of(context).textTheme.labelSmall),
                        Text('${rt(ref, 'high')}: \$${fmtAmt(present.reduce((a, b) => a > b ? a : b))}',
                            style: Theme.of(context).textTheme.labelSmall),
                      ],
                    ),
                  ],
                ),
    );
  }
}

// ───────────────────────── Exchange rate bar ─────────────────────────

class ExchangeRateBarW extends ConsumerStatefulWidget {
  const ExchangeRateBarW({super.key});

  @override
  ConsumerState<ExchangeRateBarW> createState() => _ExchangeRateBarWState();
}

class _ExchangeRateBarWState extends ConsumerState<ExchangeRateBarW> {
  ExchangeRates? _rates;

  @override
  void initState() {
    super.initState();
    fetchExchangeRates().then((r) {
      if (mounted) setState(() => _rates = r);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_rates == null) return const SizedBox.shrink();
    final dateLabel = '${kMonthAbbrev[_rates!.updatedAt.month - 1]} ${_rates!.updatedAt.day}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.10),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(rt(ref, 'usdEquals'),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.blue.shade800)),
              Text(dateLabel, style: TextStyle(fontSize: 11, color: Colors.blue.shade600)),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: trackedCurrencies.map((c) {
                final code = c['code']!;
                final rate = _rates!.rates[code];
                if (rate == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(c['flag']!, style: const TextStyle(fontSize: 13)),
                      const SizedBox(width: 3),
                      Text(_fmtRate(rate, code),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.blue.shade900)),
                      const SizedBox(width: 2),
                      Text(code, style: TextStyle(fontSize: 10, color: Colors.blue.shade500)),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  String _fmtRate(double rate, String code) {
    final decimals = currencyRateDecimals[code] ?? 2;
    final pattern = decimals == 0 ? '#,##0' : '#,##0.${'0' * decimals}';
    return NumberFormat(pattern, 'en_US').format(rate);
  }
}

// ───────────────────────── Exchange rate chart ─────────────────────────

class ExchangeRateChartW extends ConsumerStatefulWidget {
  const ExchangeRateChartW({super.key});

  @override
  ConsumerState<ExchangeRateChartW> createState() => _ExchangeRateChartWState();
}

// Matches web's COLORS array, indexed by chartCurrencies order
// (src/components/ExchangeRateChart.js:20).
const _currencyColors = [
  Color(0xFF3B82F6), Color(0xFF8B5CF6), Color(0xFFEC4899), Color(0xFFF59E0B),
  Color(0xFF10B981), Color(0xFFEF4444), Color(0xFF06B6D4), Color(0xFFF97316),
];

Color _currencyColor(String code) {
  final idx = chartCurrencies.indexWhere((c) => c['code'] == code);
  return _currencyColors[idx % _currencyColors.length];
}

class _ExchangeRateChartWState extends ConsumerState<ExchangeRateChartW> {
  // Multi-select, like web's `currencies` (defaults to just SGD).
  final Set<String> _currencies = {'SGD'};
  int _range = 6;
  bool _loading = false;
  List<String> _labels = [];
  final Map<String, List<double?>> _valuesByCurrency = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _toggleCurrency(String code) {
    setState(() {
      if (_currencies.contains(code)) {
        if (_currencies.length > 1) _currencies.remove(code);
      } else {
        _currencies.add(code);
      }
    });
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final months = pastMonthKeys(_range);
    await Future.wait(_currencies.map((code) async {
      final values = <double?>[];
      for (final m in months) {
        values.add(await fetchHistoricalRate(code, m));
      }
      _valuesByCurrency[code] = values;
    }));
    if (!mounted) return;
    setState(() {
      _labels = [for (final m in months) kMonthAbbrev[int.parse(m.split('-')[1]) - 1]];
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final series = {for (final c in _currencies) c: _valuesByCurrency[c] ?? const <double?>[]};
    final colors = {for (final c in _currencies) c: _currencyColor(c)};
    final anyPresent = series.values.expand((v) => v).whereType<double>().isNotEmpty;

    return InsightCard(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            Text('💵 ${rt(ref, 'usdEquals')}',
                style: TextStyle(fontWeight: FontWeight.w600, color: Colors.blue.shade700)),
            if (_loading) ...[
              const SizedBox(width: 6),
              const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ]),
          _rangeSelector(context, _range, Colors.blue.shade600, (r) {
            setState(() => _range = r);
            _load();
          }),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: chartCurrencies.map((c) {
                final code = c['code']!;
                final selected = _currencies.contains(code);
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text('${c['flag']} $code', style: const TextStyle(fontSize: 11)),
                    selected: selected,
                    selectedColor: _currencyColor(code),
                    labelStyle: selected ? const TextStyle(color: Colors.white) : null,
                    onSelected: (_) => _toggleCurrency(code),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          !anyPresent
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(_loading ? rt(ref, 'loading') : rt(ref, 'noData'),
                      style: Theme.of(context).textTheme.labelSmall, textAlign: TextAlign.center),
                )
              : SizedBox(
                  height: 160,
                  child: _multiLineChart(
                    series: series,
                    colors: colors,
                    labels: _labels,
                    tooltipLabel: (code, v) => '${v.toStringAsFixed(4)} $code',
                  ),
                ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final code in _currencies)
                Builder(builder: (context) {
                  final vals = (series[code] ?? const []).whereType<double>().toList();
                  if (vals.isEmpty) return const SizedBox.shrink();
                  final lo = vals.reduce((a, b) => a < b ? a : b);
                  final hi = vals.reduce((a, b) => a > b ? a : b);
                  final flag = chartCurrencies.firstWhere((c) => c['code'] == code)['flag'];
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration:
                            BoxDecoration(color: _currencyColor(code), shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 4),
                      Text('$flag $code ', style: Theme.of(context).textTheme.labelSmall),
                      Text('${rt(ref, 'low')}: ',
                          style: Theme.of(context).textTheme.labelSmall),
                      Text(lo.toStringAsFixed(4),
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w600, color: Colors.green.shade600)),
                      Text('  ${rt(ref, 'high')}: ',
                          style: Theme.of(context).textTheme.labelSmall),
                      Text(hi.toStringAsFixed(4),
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w600, color: Colors.red.shade400)),
                    ],
                  );
                }),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Oil price chart ─────────────────────────

// Matches web's COLORS array, indexed by FuelType.values order
// (octane92, octane95, diesel, natGas) — src/components/OilPriceChart.js:30.
const _fuelColors = [Color(0xFFF97316), Color(0xFFEF4444), Color(0xFF8B5CF6), Color(0xFF10B981)];

Color _fuelColor(FuelType t) => _fuelColors[FuelType.values.indexOf(t)];

String _fmtFuelValue(double v, int decimals) => '\$${v.toStringAsFixed(decimals)}';

class OilPriceChartW extends ConsumerStatefulWidget {
  const OilPriceChartW({super.key});

  @override
  ConsumerState<OilPriceChartW> createState() => _OilPriceChartWState();
}

class _OilPriceChartWState extends ConsumerState<OilPriceChartW> {
  // Multi-select, like web's `typeIds` (defaults to just Octane 92).
  final Set<FuelType> _types = {FuelType.octane92};
  int _range = 6;
  bool _loading = false;
  final Map<String, Map<String, double>?> _historyByFunc = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _toggleType(FuelType t) {
    setState(() {
      if (_types.contains(t)) {
        if (_types.length > 1) _types.remove(t);
      } else {
        _types.add(t);
      }
    });
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final funcs = _types.map((t) => t.apiFunc).toSet();
    await Future.wait(funcs.map((func) async {
      final history = await fetchOilPriceHistoryByFunc(func);
      _historyByFunc[func] = history;
    }));
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final months = pastMonthKeys(_range);
    final labels = [for (final m in months) kMonthAbbrev[int.parse(m.split('-')[1]) - 1]];

    final series = <String, List<double?>>{};
    final colors = <String, Color>{};
    for (final t in FuelType.values) {
      if (!_types.contains(t)) continue;
      final history = _historyByFunc[t.apiFunc];
      series[t.name] = months.map((m) {
        final raw = history?[m];
        return raw == null ? null : convertFuelValue(t, raw);
      }).toList();
      colors[t.name] = _fuelColor(t);
    }
    final anyPresent = series.values.expand((v) => v).whereType<double>().isNotEmpty;

    final headerLabel = _types.length == 1
        ? '🛢️ ${_types.first.label} (${_types.first.unit})'
        : '🛢️ ${rt(ref, 'fuelPrices')}';

    return InsightCard(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(children: [
              Flexible(
                child: Text(headerLabel,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w600, color: Colors.orange.shade800)),
              ),
              if (_loading) ...[
                const SizedBox(width: 6),
                const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ]),
          ),
          _rangeSelector(context, _range, Colors.orange.shade700, (r) {
            setState(() => _range = r);
            _load();
          }),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final t in FuelType.values) ...[
                  ChoiceChip(
                    label: Text('${t.icon} ${t.label}', style: const TextStyle(fontSize: 11)),
                    selected: _types.contains(t),
                    selectedColor: _fuelColor(t),
                    labelStyle: _types.contains(t) ? const TextStyle(color: Colors.white) : null,
                    onSelected: (_) => _toggleType(t),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          !anyPresent
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(_loading ? rt(ref, 'loading') : rt(ref, 'noData'),
                      style: Theme.of(context).textTheme.labelSmall, textAlign: TextAlign.center),
                )
              : SizedBox(
                  height: 160,
                  child: _multiLineChart(
                    series: series,
                    colors: colors,
                    labels: labels,
                    tooltipLabel: (key, v) {
                      final t = FuelType.values.firstWhere((x) => x.name == key);
                      return '${t.icon} ${t.label}: ${_fmtFuelValue(v, t.decimals)}';
                    },
                  ),
                ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              for (final t in FuelType.values)
                if (_types.contains(t))
                  Builder(builder: (context) {
                    final vals = (series[t.name] ?? const []).whereType<double>().toList();
                    if (vals.isEmpty) return const SizedBox.shrink();
                    final lo = vals.reduce((a, b) => a < b ? a : b);
                    final hi = vals.reduce((a, b) => a > b ? a : b);
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: _fuelColor(t), shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 4),
                        Text('${t.icon} ${t.label}: ',
                            style: Theme.of(context).textTheme.labelSmall),
                        Text('${_fmtFuelValue(lo, t.decimals)} – ${_fmtFuelValue(hi, t.decimals)}',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(fontWeight: FontWeight.w600)),
                      ],
                    );
                  }),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Currency converter ─────────────────────────

const _converterCurrencies = [
  {'code': 'USD', 'flag': '🇺🇸'},
  {'code': 'SGD', 'flag': '🇸🇬'},
  {'code': 'THB', 'flag': '🇹🇭'},
  {'code': 'MMK', 'flag': '🇲🇲'},
  {'code': 'EUR', 'flag': '🇪🇺'},
  {'code': 'GBP', 'flag': '🇬🇧'},
  {'code': 'JPY', 'flag': '🇯🇵'},
  {'code': 'CNY', 'flag': '🇨🇳'},
  {'code': 'KRW', 'flag': '🇰🇷'},
  {'code': 'AUD', 'flag': '🇦🇺'},
];

class CurrencyConverterCard extends ConsumerStatefulWidget {
  const CurrencyConverterCard({super.key});

  @override
  ConsumerState<CurrencyConverterCard> createState() => _CurrencyConverterCardState();
}

class _CurrencyConverterCardState extends ConsumerState<CurrencyConverterCard> {
  final _amountCtrl = TextEditingController(text: '1');
  String _from = 'USD';
  String _to = 'SGD';
  Map<String, double>? _rates;

  @override
  void initState() {
    super.initState();
    fetchExchangeRates().then((r) {
      if (mounted) setState(() => _rates = {...?r?.rates, 'USD': 1.0});
    });
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_rates == null) return const SizedBox.shrink();
    final available = _converterCurrencies.where((c) => _rates!.containsKey(c['code'])).toList();
    if (available.isEmpty) return const SizedBox.shrink();
    // Rates may not include every currency (e.g. offline) — fall back to
    // whatever's actually available rather than crashing the dropdowns.
    final availableCodes = available.map((c) => c['code']).toSet();
    final from = availableCodes.contains(_from) ? _from : available.first['code']!;
    final to = availableCodes.contains(_to) ? _to : available.last['code']!;
    final fromRate = _rates![from] ?? 1;
    final toRate = _rates![to] ?? 1;
    final amount = double.tryParse(_amountCtrl.text) ?? 0;
    final result = amount * (toRate / fromRate);
    final rate1 = toRate / fromRate;
    final scheme = Theme.of(context).colorScheme;

    return InsightCard(
      title: Text(rt(ref, 'currencyConverter'),
          style: TextStyle(fontWeight: FontWeight.w600, color: scheme.primary)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 70,
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(child: _currencyDropdown(available, from, (v) => setState(() => _from = v))),
              IconButton(
                tooltip: rt(ref, 'swapCurrencies'),
                icon: const Icon(Icons.swap_horiz),
                onPressed: () => setState(() {
                  _from = to;
                  _to = from;
                }),
              ),
              Expanded(child: _currencyDropdown(available, to, (v) => setState(() => _to = v))),
            ],
          ),
          if (amount > 0) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${_amountCtrl.text} $from =', style: Theme.of(context).textTheme.labelSmall),
                  Text('${_fmtResult(result, to)} $to',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: scheme.primary)),
                  Text('1 $from = ${_fmtResult(rate1, to)} $to', style: Theme.of(context).textTheme.labelSmall),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _fmtResult(double n, String code) {
    final decimals = ['JPY', 'MMK'].contains(code) ? 0 : 4;
    return n.toStringAsFixed(decimals);
  }

  Widget _currencyDropdown(List<Map<String, String>> available, String value, ValueChanged<String> onChanged) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        isDense: true,
        items: available
            .map((c) => DropdownMenuItem(value: c['code'], child: Text('${c['flag']} ${c['code']}', style: const TextStyle(fontSize: 12))))
            .toList(),
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }
}
