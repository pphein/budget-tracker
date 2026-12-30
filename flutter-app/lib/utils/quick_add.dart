import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/tag.dart';

class QuickAddResult {
  final double amount;
  final Tag? tag;
  const QuickAddResult({required this.amount, this.tag});
}

/// Fill data waiting to be applied to the OTHER tab's `AddTransactionForm`
/// after a quick-add parse matches a tag of a different type than the one
/// currently active — matches web's `handleQuickAddParse` (App.js:618-626),
/// which calls `setActiveTab(result.type)` before filling the form. Flutter
/// keeps separate per-tab form state (unlike web's single top-level
/// amount/tag state), so the tab switch alone doesn't carry the parsed
/// values across — this provider is the hand-off. The destination tab's
/// `AddTransactionForm` consumes and clears it on its next build.
class PendingQuickAdd {
  final Tag tag;
  final double amount;
  const PendingQuickAdd({required this.tag, required this.amount});
}

final pendingQuickAddProvider = StateProvider<PendingQuickAdd?>((ref) => null);

final RegExp _trailingNumber =
    RegExp(r'([\d,]+(?:\.\d+)?)\s*([kK])?(?!.*[\d,]+(?:\.\d+)?\s*[kK]?)');

/// Extracts the LAST numeric token in [text] as the amount (supports a
/// trailing k/K multiplier for thousands, strips thousands-separator
/// commas), then fuzzy-matches the remaining words against [tags]' names:
/// exact word match scores `name.length + 10`; a partial substring overlap
/// on words longer than 2 chars scores `name.length`. Returns null amount
/// if no number is found; tag is null if no confident match exists.
QuickAddResult? parseQuickAdd(String text, List<Tag> tags) {
  final match = _trailingNumber.firstMatch(text);
  if (match == null) return null;

  final numStr = match.group(1)!.replaceAll(',', '');
  var amount = double.tryParse(numStr);
  if (amount == null) return null;
  if (match.group(2) != null) amount *= 1000;

  final remaining = text.replaceRange(match.start, match.end, ' ').toLowerCase();
  final words = remaining.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

  Tag? bestTag;
  var bestScore = 0;
  for (final tag in tags) {
    final nameLower = tag.name.toLowerCase();
    final nameWords = nameLower.split(RegExp(r'\s+'));
    var score = 0;
    if (words.any((w) => nameWords.contains(w))) {
      score = tag.name.length + 10;
    } else if (words.any((w) => w.length > 2 && nameLower.contains(w))) {
      score = tag.name.length;
    }
    if (score > bestScore) {
      bestScore = score;
      bestTag = tag;
    }
  }

  return QuickAddResult(amount: amount, tag: bestTag);
}
