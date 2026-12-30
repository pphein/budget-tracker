import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/settings_provider.dart';

/// Small local i18n table for strings specific to the backup export/restore
/// flow that aren't already in lib/i18n/strings.dart.
const Map<String, Map<String, String>> _strings = {
  'en': {
    'export.title': 'Backup Data',
    'export.chooseDesc':
        'Choose a password to encrypt your backup file. You\'ll need it to restore this backup later.',
    'export.confirmDesc': 'Re-enter the password to confirm.',
    'export.passwordHint': 'Backup password',
    'export.confirmHint': 'Confirm password',
    'export.tooShort': 'Password must be at least 6 characters',
    'export.mismatch': 'Passwords don\'t match — try again',
    'export.failed': 'Backup failed — please try again',
    'export.continueBtn': 'Continue',
    'export.encryptBtn': 'Encrypt & Continue',
    'export.encrypting': 'Encrypting…',
    'export.ready': 'Your backup is encrypted and ready.',
    'export.save': 'Save to Device',
    'export.share': 'Share…',
    'export.saved': 'Backup saved',
    'export.cancelled': 'Save cancelled',
    'restore.title': 'Restore Backup',
    'restore.pickPrompt': 'Tap to select a backup file',
    'restore.invalidFile': 'This doesn\'t look like a valid backup file',
    'restore.passwordPrompt': 'Enter the password for this backup file',
    'restore.continueBtn': 'Continue',
    'restore.wrongPassword': 'Incorrect password',
    'restore.failed': 'Restore failed — the file may be corrupted',
    'restore.confirmTitle': 'Replace all data?',
    'restore.confirmBody':
        'This will permanently delete all current transactions, categories, goals, reminders, and other data on this device and replace them with the contents of this backup. This cannot be undone.',
    'restore.confirmAction': 'Yes, replace everything',
    'restore.restoring': 'Restoring…',
    'restore.done': 'Backup restored successfully',
    'restore.doneHint': 'Your restored data is now shown throughout the app.',
  },
  'my': {
    'export.title': 'ဒေတာ ကူးယူသိမ်းဆည်းမည်',
    'export.chooseDesc':
        'သင့်ဘက်အပ် ဖိုင်ကို လျှို့ဝှက်ရန် စကားဝှက်တစ်ခု ရွေးချယ်ပါ။ နောက်မှ ပြန်ယူရန် ၎င်းကို လိုအပ်ပါမည်။',
    'export.confirmDesc': 'အတည်ပြုရန် စကားဝှက်ကို ထပ်မံ ရိုက်ထည့်ပါ။',
    'export.passwordHint': 'ဘက်အပ် စကားဝှက်',
    'export.confirmHint': 'စကားဝှက် အတည်ပြုပါ',
    'export.tooShort': 'စကားဝှက်သည် အနည်းဆုံး အက္ခရာ ၆ လုံး ရှိရပါမည်',
    'export.mismatch': 'စကားဝှက်များ မကိုက်ညီပါ — ထပ်ကြိုးစားပါ',
    'export.failed': 'ဘက်အပ် မအောင်မြင်ပါ — ထပ်ကြိုးစားပါ',
    'export.continueBtn': 'ဆက်လက်လုပ်ဆောင်မည်',
    'export.encryptBtn': 'လျှို့ဝှက်ပြီး ဆက်လုပ်မည်',
    'export.encrypting': 'လျှို့ဝှက်နေသည်…',
    'export.ready': 'သင့်ဘက်အပ်ကို လျှို့ဝှက်ပြီး အသင့်ဖြစ်ပါပြီ။',
    'export.save': 'စက်ထဲသို့ သိမ်းမည်',
    'export.share': 'မျှဝေမည်…',
    'export.saved': 'ဘက်အပ် သိမ်းဆည်းပြီးပါပြီ',
    'export.cancelled': 'သိမ်းဆည်းခြင်း ပယ်ဖျက်ထားသည်',
    'restore.title': 'ဘက်အပ် ပြန်ယူမည်',
    'restore.pickPrompt': 'ဘက်အပ်ဖိုင် ရွေးရန် နှိပ်ပါ',
    'restore.invalidFile': 'ဤဖိုင်သည် မှန်ကန်သော ဘက်အပ်ဖိုင် မဟုတ်ပါ',
    'restore.passwordPrompt': 'ဤဘက်အပ်ဖိုင်၏ စကားဝှက်ကို ထည့်ပါ',
    'restore.continueBtn': 'ဆက်လက်လုပ်ဆောင်မည်',
    'restore.wrongPassword': 'စကားဝှက် မှားနေသည်',
    'restore.failed': 'ပြန်ယူခြင်း မအောင်မြင်ပါ — ဖိုင် ပျက်စီးနေနိုင်သည်',
    'restore.confirmTitle': 'ဒေတာအားလုံး အစားထိုးမည်လား?',
    'restore.confirmBody':
        'ဤစက်ပေါ်ရှိ လက်ရှိ ငွေစာရင်းများ၊ အမျိုးအစားများ၊ ရည်မှန်းချက်များ၊ သတိပေးချက်များနှင့် အခြားဒေတာအားလုံးကို အပြီးဖျက်ပြီး ဤဘက်အပ်ပါ အကြောင်းအရာများဖြင့် အစားထိုးပါမည်။ ဤလုပ်ဆောင်ချက်ကို ပြန်ပြင်၍ မရပါ။',
    'restore.confirmAction': 'ဟုတ်ကဲ့၊ အားလုံး အစားထိုးမည်',
    'restore.restoring': 'ပြန်ယူနေသည်…',
    'restore.done': 'ဘက်အပ် ပြန်ယူခြင်း အောင်မြင်ပါသည်',
    'restore.doneHint': 'ပြန်ယူထားသော ဒေတာကို အက်ပ်တစ်လျှောက် ယခုမြင်ရပါမည်။',
  },
};

String bt(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return _strings[lang]?[key] ?? _strings['en']![key] ?? key;
}
