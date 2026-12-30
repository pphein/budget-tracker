import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/settings_provider.dart';

/// Small local i18n table for QR-flow strings not already in
/// lib/i18n/strings.dart.
const Map<String, Map<String, String>> _strings = {
  'en': {
    'share.buildError': 'Could not build share code',
    'import.invalid': 'That doesn\'t look like a valid setup code',
    'import.invalidTxns': 'Could not import these transactions',
    'import.success': 'Setup imported',
    'import.summary': 'Adds {tags} new categories, {accounts} new accounts, {limits} budget limits.',
    'import.nothingNew': 'Nothing new to add — everything in this code already exists.',
    'import.txnsDesc':
        'Paste the text copied from another device\'s "Share Transactions" screen. This adds the listed transactions to your own list.',
    'import.preview': 'Preview ({count} transaction{s})',
    'import.andMore': '…and {count} more',
    'import.importCount': 'Import {count} transaction{s}',
    'import.importing': 'Importing…',
    'scan.openScanner': 'Open Scanner',
    'share.txnsTitle': 'Share Transactions',
    'share.txnsDesc': 'Have the other person paste this code into Import to add these to their own list',
  },
  'my': {
    'share.buildError': 'မျှဝေရန်ကုဒ် ဖန်တီးမရပါ',
    'import.invalid': 'ဤသည်မှာ မှန်ကန်သော ဆက်တင်ကုဒ် ဖြစ်ပုံမရပါ',
    'import.invalidTxns': 'ဤငွေစာရင်းများကို ထည့်သွင်း၍မရပါ',
    'import.success': 'ဆက်တင် ထည့်သွင်းပြီးပါပြီ',
    'import.summary':
        'အမျိုးအစားအသစ် {tags}၊ အကောင့်အသစ် {accounts}၊ ဘတ်ဂျက်ကန့်သတ်ချက် {limits} ထည့်မည်။',
    'import.nothingNew': 'ထည့်စရာ အသစ်မရှိပါ — ဤကုဒ်ရှိသမျှ ရှိပြီးသားဖြစ်သည်။',
    'import.txnsDesc':
        'အခြားစက်၏ "ငွေစာရင်းများ မျှဝေမည်" မျက်နှာပြင်မှ ကူးယူထားသော စာသားကို ကူးထည့်ပါ။ ၎င်းသည် ဖော်ပြထားသော ငွေစာရင်းများကို သင့်စာရင်းသို့ ထည့်သွင်းပေးပါမည်။',
    'import.preview': 'အကြိုကြည့်ရှုမှု ({count} ငွေစာရင်း{s})',
    'import.andMore': '…နှင့် နောက်ထပ် {count}',
    'import.importCount': 'ငွေစာရင်း {count}{s} ထည့်သွင်းမည်',
    'import.importing': 'ထည့်သွင်းနေသည်…',
    'scan.openScanner': 'စကင်နာ ဖွင့်မည်',
    'share.txnsTitle': 'ငွေစာရင်းများ မျှဝေမည်',
    'share.txnsDesc': 'အခြားသူအား ဤကုဒ်ကို သူ၏ ထည့်သွင်းခြင်းတွင် ကူးထည့်ခိုင်းပြီး သူ့စာရင်းထဲ ထည့်သွင်းခိုင်းပါ',
  },
};

String qt(WidgetRef ref, String key, [Map<String, String>? vars]) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  var s = _strings[lang]?[key] ?? _strings['en']![key] ?? key;
  if (vars != null) {
    for (final entry in vars.entries) {
      s = s.replaceAll('{${entry.key}}', entry.value);
    }
  }
  return s;
}
