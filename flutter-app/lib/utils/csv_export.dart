import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// CSV export, matching web's `src/utils/csvExport.js`.
///
/// Prefixes any text cell starting with `=+-@|`, tab or CR with a leading `'` — same
/// spreadsheet-formula-injection guard as web's `sanitizeCell`.
String _csvCell(Object? value) {
  final s = value?.toString() ?? '';
  // Strings only, so negative numbers stay numeric.
  final guarded =
      value is String && RegExp(r'^[=+\-@|\t\r]').hasMatch(s) ? "'$s" : s;
  if (RegExp(r'[",\r\n]').hasMatch(guarded)) {
    return '"${guarded.replaceAll('"', '""')}"';
  }
  return guarded;
}

String buildCsv(List<String> headers, List<List<Object?>> rows) {
  final buffer = StringBuffer();
  buffer.writeln(headers.map(_csvCell).join(','));
  for (final row in rows) {
    buffer.writeln(row.map(_csvCell).join(','));
  }
  return buffer.toString();
}

Future<void> shareCsv(String csv, String filename) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$filename');
  // The BOM makes Excel read the file as UTF-8 (needed for Burmese text).
  await file.writeAsString('\uFEFF$csv');
  await Share.shareXFiles([XFile(file.path, mimeType: 'text/csv')]);
}
