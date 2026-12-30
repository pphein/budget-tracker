import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/settings_provider.dart';

/// Small local string table for the balance-tab report widgets — strings
/// here don't exist yet in lib/i18n/strings.dart (a shared file owned by
/// another batch), so they're kept local with the same {en, my} shape as
/// `kStrings` and looked up the same way `t()` does.
const Map<String, Map<String, String>> _kReportStrings = {
  'en': {
    'budget.title': 'Budget Limits',
    'budget.over': '(over!)',
    'breakdown.expense': 'Expense Breakdown',
    'breakdown.income': 'Income Breakdown',
    'forecast.title': 'Month Forecast',
    'forecast.day': 'Day',
    'forecast.spent': 'Spent so far',
    'forecast.projected': 'Projected total',
    'forecast.remaining': 'Remaining',
    'forecast.limit': 'Budget limit',
    'forecast.progress': 'Month progress',
    'envelope.title': 'Envelopes',
    'envelope.available': 'available',
    'envelope.over': '(overspent!)',
    'chart.title': 'Balance',
    'chart.daily': 'Daily',
    'chart.monthly': 'Monthly',
    'chart.yearly': 'Yearly',
    'chart.noData': 'No data for the selected range.',
    'chart.income': 'Income',
    'chart.expense': 'Expense',
    'chart.rollingAvg': 'Rolling avg',
    'accounts.cleared': 'Cleared',
    'networth.manage': 'Details',
  },
  'my': {
    'budget.title': 'ဘတ်ဂျက်ကန့်သတ်ချက်',
    'budget.over': '(ကျော်လွန်)',
    'breakdown.expense': 'အသုံးစရိတ် ခွဲခြမ်းစိတ်ဖြာမှု',
    'breakdown.income': 'ဝင်ငွေ ခွဲခြမ်းစိတ်ဖြာမှု',
    'forecast.title': 'လစဉ်ခန့်မှန်းချက်',
    'forecast.day': 'ရက်',
    'forecast.spent': 'ယခုအထိ သုံးပြီး',
    'forecast.projected': 'ခန့်မှန်းစုစုပေါင်း',
    'forecast.remaining': 'ကျန်ငွေ',
    'forecast.limit': 'ဘတ်ဂျက်ကန့်သတ်ချက်',
    'forecast.progress': 'လချင်း တိုးတက်မှု',
    'envelope.title': 'အိတ်ငွေစီမံမှု',
    'envelope.available': 'ကျန်ရှိငွေ',
    'envelope.over': '(ပိုသုံးထား)',
    'chart.title': 'လက်ကျန်',
    'chart.daily': 'နေ့စဉ်',
    'chart.monthly': 'လစဉ်',
    'chart.yearly': 'နှစ်စဉ်',
    'chart.noData': 'ရွေးချယ်ထားသောကာလအတွက် အချက်အလက်မရှိပါ။',
    'chart.income': 'ဝင်ငွေ',
    'chart.expense': 'ထွက်ငွေ',
    'chart.rollingAvg': 'ပျမ်းမျှတန်ဖိုး',
    'accounts.cleared': 'အတည်ပြုပြီး',
    'networth.manage': 'အသေးစိတ်',
  },
};

String rt(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _kReportStrings[lang]?[key] ?? _kReportStrings['en']?[key] ?? key;
}
