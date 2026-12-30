import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const List<Map<String, String>> trackedCurrencies = [
  {'code': 'MMK', 'flag': '🇲🇲'},
  {'code': 'SGD', 'flag': '🇸🇬'},
  {'code': 'THB', 'flag': '🇹🇭'},
  {'code': 'EUR', 'flag': '🇪🇺'},
  {'code': 'GBP', 'flag': '🇬🇧'},
  {'code': 'JPY', 'flag': '🇯🇵'},
  {'code': 'CNY', 'flag': '🇨🇳'},
  {'code': 'KRW', 'flag': '🇰🇷'},
  {'code': 'AUD', 'flag': '🇦🇺'},
];

/// Chart-specific currency list — matches web's `CHART_CURRENCIES`
/// (src/utils/exchangeHistory.js:25-34) exactly, which deliberately excludes
/// KRW (present in the bar's `trackedCurrencies` above, but not the chart).
const List<Map<String, String>> chartCurrencies = [
  {'code': 'SGD', 'flag': '🇸🇬'},
  {'code': 'THB', 'flag': '🇹🇭'},
  {'code': 'MMK', 'flag': '🇲🇲'},
  {'code': 'EUR', 'flag': '🇪🇺'},
  {'code': 'GBP', 'flag': '🇬🇧'},
  {'code': 'JPY', 'flag': '🇯🇵'},
  {'code': 'CNY', 'flag': '🇨🇳'},
  {'code': 'AUD', 'flag': '🇦🇺'},
];

/// Decimal places per currency when formatting a rate, matching the web
/// app's ExchangeRateBar.js exactly.
const Map<String, int> currencyRateDecimals = {
  'MMK': 0,
  'SGD': 4,
  'THB': 2,
  'EUR': 4,
  'GBP': 4,
  'JPY': 2,
  'CNY': 4,
  'KRW': 0,
  'AUD': 4,
};

const _kRatesCache = 'exchangeRatesCache';
const _kRatesUpdatedAt = 'exchangeRatesUpdatedAt';
const _ttl = Duration(hours: 1);

class ExchangeRates {
  final Map<String, double> rates; // per 1 USD
  final DateTime updatedAt;
  const ExchangeRates({required this.rates, required this.updatedAt});
}

/// Fetches current USD-based rates from open.er-api.com, 1h TTL cache in
/// SharedPreferences.
Future<ExchangeRates?> fetchExchangeRates({bool forceRefresh = false}) async {
  final prefs = await SharedPreferences.getInstance();
  final cachedAtStr = prefs.getString(_kRatesUpdatedAt);
  if (!forceRefresh && cachedAtStr != null) {
    final cachedAt = DateTime.parse(cachedAtStr);
    if (DateTime.now().difference(cachedAt) < _ttl) {
      final cached = prefs.getString(_kRatesCache);
      if (cached != null) {
        final map = (jsonDecode(cached) as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, (v as num).toDouble()));
        return ExchangeRates(rates: map, updatedAt: cachedAt);
      }
    }
  }

  try {
    final res = await http
        .get(Uri.parse('https://open.er-api.com/v6/latest/USD'))
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final rates = (body['rates'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as num).toDouble()));
    final now = DateTime.now();
    await prefs.setString(_kRatesCache, jsonEncode(rates));
    await prefs.setString(_kRatesUpdatedAt, now.toIso8601String());
    return ExchangeRates(rates: rates, updatedAt: now);
  } catch (_) {
    return null;
  }
}

/// Monthly historical rate for [currency]/[yearMonth] ("YYYY-MM"), cached
/// indefinitely once fetched (historical data doesn't change).
Future<double?> fetchHistoricalRate(String currency, String yearMonth) async {
  final prefs = await SharedPreferences.getInstance();
  final cacheKey = 'exchangeHistory.$currency';
  final cachedRaw = prefs.getString(cacheKey);
  final cache = cachedRaw == null
      ? <String, double>{}
      : (jsonDecode(cachedRaw) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, (v as num).toDouble()));

  if (cache.containsKey(yearMonth)) return cache[yearMonth];

  try {
    final date = '$yearMonth-01';
    final url =
        'https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@$date/v1/currencies/usd.json';
    final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final rate = (body['usd'] as Map<String, dynamic>)[currency.toLowerCase()];
    if (rate == null) return null;
    final value = (rate as num).toDouble();
    cache[yearMonth] = value;
    await prefs.setString(cacheKey, jsonEncode(cache));
    return value;
  } catch (_) {
    return null;
  }
}
