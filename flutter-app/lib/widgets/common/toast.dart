import 'package:flutter/material.dart';

/// Bottom floating auto-dismiss message pill — equivalent to the original
/// app's Toast.js.
void showToast(BuildContext context, String message, {bool isError = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: isError ? scheme.errorContainer : scheme.inverseSurface,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ));
}
