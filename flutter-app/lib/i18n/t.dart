import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/settings_provider.dart';
import 'strings.dart';

/// `t(ref, 'settings.title')` — looks up the current language from
/// [languageProvider] and falls back through strings.dart's chain.
String t(WidgetRef ref, String key) {
  final lang = ref.watch(languageProvider).valueOrNull ?? 'en';
  return tr(lang, key);
}
