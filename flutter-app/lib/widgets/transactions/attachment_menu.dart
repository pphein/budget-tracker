import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'attachment_store.dart';
import 'txn_strings.dart';

enum AttachmentAction { camera, gallery, batch }

/// Bottom-sheet menu offering Camera / Gallery / Batch Receipts — equivalent
/// to the original app's AttachmentMenu.js (extended with a "Batch Receipts"
/// entry that hands off to the OCR review screen).
Future<AttachmentAction?> showAttachmentMenu(
  BuildContext context,
  WidgetRef ref, {
  bool includeBatch = true,
}) {
  return showModalBottomSheet<AttachmentAction>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(tt(ref, 'txn.camera')),
            onTap: () => Navigator.of(context).pop(AttachmentAction.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(tt(ref, 'txn.gallery')),
            onTap: () => Navigator.of(context).pop(AttachmentAction.gallery),
          ),
          if (includeBatch)
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(tt(ref, 'txn.batchReceipts')),
              onTap: () => Navigator.of(context).pop(AttachmentAction.batch),
            ),
        ],
      ),
    ),
  );
}

/// Picks a single image from [source] and copies it into app storage,
/// returning the stored path, or null if the user cancelled.
Future<String?> pickAndStoreImage(ImageSource source) async {
  final picked = await ImagePicker().pickImage(source: source, imageQuality: 70);
  if (picked == null) return null;
  return storeAttachment(picked.path);
}
