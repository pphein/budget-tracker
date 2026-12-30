import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Matches web's `TYPES` (src/components/OilPriceChart.js) exactly, including
/// its data-sharing quirk: Octane 92 and Diesel both proxy the WTI series
/// (there's no distinct diesel feed on Alpha Vantage's free tier), while
/// Octane 95 uses Brent and Natural Gas uses its own series with a different
/// unit (USD/MMBtu, not USD/barrel — no barrel-to-liter conversion applies).
enum FuelType { octane92, octane95, diesel, natGas }

extension FuelTypeInfo on FuelType {
  static const _apiFunc = {
    FuelType.octane92: 'WTI',
    FuelType.octane95: 'BRENT',
    FuelType.diesel: 'WTI',
    FuelType.natGas: 'NATURAL_GAS',
  };
  static const _label = {
    FuelType.octane92: 'Octane 92',
    FuelType.octane95: 'Octane 95',
    FuelType.diesel: 'Diesel',
    FuelType.natGas: 'Natural Gas',
  };
  static const _icon = {
    FuelType.octane92: '⛽',
    FuelType.octane95: '⛽',
    FuelType.diesel: '🚛',
    FuelType.natGas: '🔥',
  };

  String get apiFunc => _apiFunc[this]!;
  String get label => _label[this]!;
  String get icon => _icon[this]!;
  bool get isPerLiter => this != FuelType.natGas;
  String get unit => isPerLiter ? 'USD/L' : 'USD/MMBtu';
  int get decimals => isPerLiter ? 4 : 2;
}

const _ttl = Duration(hours: 24);
const _bblToLiter = 158.987;

/// Monthly price series ("YYYY-MM" -> native unit, USD/barrel or
/// USD/MMBtu) from Alpha Vantage's demo endpoint, keyed by `apiFunc` so
/// Octane 92 and Diesel share one cached fetch (same underlying WTI series),
/// matching web's `uniqueFuncs` dedup.
Future<Map<String, double>?> fetchOilPriceHistoryByFunc(String apiFunc) async {
  final prefs = await SharedPreferences.getInstance();
  final cacheKey = 'oilPriceHistory.$apiFunc';
  final cachedAtKey = '$cacheKey.cachedAt';
  final cachedAtStr = prefs.getString(cachedAtKey);

  if (cachedAtStr != null) {
    final cachedAt = DateTime.parse(cachedAtStr);
    if (DateTime.now().difference(cachedAt) < _ttl) {
      final cachedRaw = prefs.getString(cacheKey);
      if (cachedRaw != null) {
        return (jsonDecode(cachedRaw) as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, (v as num).toDouble()));
      }
    }
  }

  try {
    final res = await http
        .get(Uri.parse(
            'https://www.alphavantage.co/query?function=$apiFunc&interval=monthly&apikey=demo'))
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final data = body['data'] as List<dynamic>?;
    if (data == null) return null;

    final series = <String, double>{};
    for (final entry in data) {
      final date = entry['date'] as String; // YYYY-MM-DD
      final valueStr = entry['value'] as String;
      final value = double.tryParse(valueStr);
      if (value == null) continue;
      series[date.substring(0, 7)] = value;
    }

    await prefs.setString(cacheKey, jsonEncode(series));
    await prefs.setString(cachedAtKey, DateTime.now().toIso8601String());
    return series;
  } catch (_) {
    return null;
  }
}

/// Converts a raw series value (USD/barrel, or USD/MMBtu for natural gas —
/// [type.isPerLiter] distinguishes which) into the chart's display unit.
double convertFuelValue(FuelType type, double raw) =>
    type.isPerLiter ? raw / _bblToLiter : raw;
