class TaxCountry {
  final String code;
  final String flag;
  final String name;
  final String currency;
  /// Each bracket: [min, max (null = no cap), ratePercent]
  final List<List<double?>> brackets;
  const TaxCountry({
    required this.code,
    required this.flag,
    required this.name,
    required this.currency,
    required this.brackets,
  });
}

const List<TaxCountry> taxCountries = [
  TaxCountry(code: 'MM', flag: '🇲🇲', name: 'Myanmar', currency: 'MMK', brackets: [
    [0, 4800000, 0],
    [4800000, 10000000, 5],
    [10000000, 20000000, 10],
    [20000000, 30000000, 15],
    [30000000, 50000000, 20],
    [50000000, null, 25],
  ]),
  TaxCountry(code: 'SG', flag: '🇸🇬', name: 'Singapore', currency: 'SGD', brackets: [
    [0, 20000, 0],
    [20000, 30000, 2],
    [30000, 40000, 3.5],
    [40000, 80000, 7],
    [80000, 120000, 11.5],
    [120000, 160000, 15],
    [160000, 200000, 18],
    [200000, 240000, 19],
    [240000, 280000, 19.5],
    [280000, 320000, 20],
    [320000, null, 22],
  ]),
  TaxCountry(code: 'TH', flag: '🇹🇭', name: 'Thailand', currency: 'THB', brackets: [
    [0, 150000, 0],
    [150000, 300000, 5],
    [300000, 500000, 10],
    [500000, 750000, 15],
    [750000, 1000000, 20],
    [1000000, 2000000, 25],
    [2000000, 5000000, 30],
    [5000000, null, 35],
  ]),
  TaxCountry(code: 'US', flag: '🇺🇸', name: 'United States', currency: 'USD', brackets: [
    [0, 11600, 10],
    [11600, 47150, 12],
    [47150, 100525, 22],
    [100525, 191950, 24],
    [191950, 243725, 32],
    [243725, 609350, 35],
    [609350, null, 37],
  ]),
  TaxCountry(code: 'GB', flag: '🇬🇧', name: 'United Kingdom', currency: 'GBP', brackets: [
    [0, 12570, 0],
    [12570, 50270, 20],
    [50270, 125140, 40],
    [125140, null, 45],
  ]),
  TaxCountry(code: 'AU', flag: '🇦🇺', name: 'Australia', currency: 'AUD', brackets: [
    [0, 18200, 0],
    [18200, 45000, 19],
    [45000, 120000, 32.5],
    [120000, 180000, 37],
    [180000, null, 45],
  ]),
];

TaxCountry taxCountryByCode(String code) =>
    taxCountries.firstWhere((c) => c.code == code, orElse: () => taxCountries.first);

class TaxBracketLine {
  final double min;
  final double? max;
  final double rate;
  final double taxForBracket;
  const TaxBracketLine(
      {required this.min, required this.max, required this.rate, required this.taxForBracket});
}

class TaxResult {
  final double tax;
  final double effectiveRate;
  final List<TaxBracketLine> breakdown;
  const TaxResult({required this.tax, required this.effectiveRate, required this.breakdown});
}

TaxResult calculateTax(double annualIncome, String countryCode) {
  final country = taxCountryByCode(countryCode);
  var tax = 0.0;
  final breakdown = <TaxBracketLine>[];

  for (final bracket in country.brackets) {
    final min = bracket[0]!;
    final max = bracket[1];
    final rate = bracket[2]!;
    if (annualIncome <= min) continue;
    final upper = max == null ? annualIncome : (annualIncome < max ? annualIncome : max);
    final taxableInBracket = upper - min;
    if (taxableInBracket <= 0) continue;
    final bracketTax = taxableInBracket * rate / 100;
    tax += bracketTax;
    if (rate > 0) {
      breakdown.add(TaxBracketLine(min: min, max: max, rate: rate, taxForBracket: bracketTax));
    }
  }

  final effectiveRate = annualIncome > 0 ? tax / annualIncome * 100 : 0.0;
  return TaxResult(tax: tax, effectiveRate: effectiveRate, breakdown: breakdown);
}
