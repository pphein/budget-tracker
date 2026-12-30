import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Copies a picked image file into the app's own documents directory (under
/// `receipts/`) so the transaction's `attachmentPath` stays valid even if the
/// OS clears the picker's temp/cache location.
Future<String> storeAttachment(String sourcePath) async {
  final docsDir = await getApplicationDocumentsDirectory();
  final receiptsDir = Directory('${docsDir.path}/receipts');
  if (!await receiptsDir.exists()) {
    await receiptsDir.create(recursive: true);
  }
  final ext = sourcePath.contains('.') ? sourcePath.split('.').last : 'jpg';
  final destPath = '${receiptsDir.path}/${const Uuid().v4()}.$ext';
  await File(sourcePath).copy(destPath);
  return destPath;
}
