import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class GoldPrice {
  final double worldPricePerOz; // USD
  final DateTime updatedAt;
  const GoldPrice({required this.worldPricePerOz, required this.updatedAt});
}

/// Fetches the current XAU/USD spot price from goldapi.io using the user's
/// own API key (required — there is no shared default key).
Future<GoldPrice?> fetchWorldGoldPrice(String apiKey) async {
  try {
    final res = await http.get(
      Uri.parse('https://www.goldapi.io/api/XAU/USD'),
      headers: {'x-access-token': apiKey, 'Content-Type': 'application/json'},
    ).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final price = (body['price'] as num).toDouble();
    return GoldPrice(
      worldPricePerOz: double.parse(price.toStringAsFixed(2)),
      updatedAt: DateTime.now(),
    );
  } catch (_) {
    return null;
  }
}

/// Monthly historical gold price cache ("YYYY-MM" -> USD/oz), indefinite
/// cache once fetched.
Future<double?> fetchHistoricalGoldPrice(String apiKey, String yearMonth) async {
  final prefs = await SharedPreferences.getInstance();
  const cacheKey = 'goldPriceHistory';
  final cachedRaw = prefs.getString(cacheKey);
  final cache = cachedRaw == null
      ? <String, double>{}
      : (jsonDecode(cachedRaw) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, (v as num).toDouble()));

  if (cache.containsKey(yearMonth)) return cache[yearMonth];

  try {
    final dateSuffix = yearMonth.replaceAll('-', '');
    final res = await http.get(
      Uri.parse('https://www.goldapi.io/api/XAU/USD/$dateSuffix'),
      headers: {'x-access-token': apiKey, 'Content-Type': 'application/json'},
    ).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final price = double.parse(((body['price'] as num).toDouble()).toStringAsFixed(2));
    cache[yearMonth] = price;
    await prefs.setString(cacheKey, jsonEncode(cache));
    return price;
  } catch (_) {
    return null;
  }
}
