import 'package:flutter/material.dart';

/// Generic single-message OK dialog — equivalent to the original app's
/// InfoModal.js (used for lightweight validation errors).
Future<void> showInfoDialog(BuildContext context, String message, {String title = ''}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: title.isEmpty ? null : Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
