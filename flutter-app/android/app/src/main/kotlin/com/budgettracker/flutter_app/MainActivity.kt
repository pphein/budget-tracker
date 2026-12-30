package com.budgettracker.flutter_app

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity (not FlutterActivity) is required by the
// local_auth plugin's biometric prompt (lib/screens/security/pin_screen.dart,
// pin_setup_screen.dart).
class MainActivity : FlutterFragmentActivity()
