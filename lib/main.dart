// ============================================================================
// BloodNorms | main.dart
//
// Entry point for BloodNorms application.
// Initializes bindings, optional env configuration, initializes Supabase,
// and starts the app with Riverpod.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'shared/services/supabase_service.dart';

export 'app/app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load optional compile-time opted-in env file (never bundle secrets in web assets)
  if (const bool.fromEnvironment('USE_DOTENV', defaultValue: false)) {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {}
  }

  // Initialize Supabase client
  await SupabaseService().initialize();

  runApp(
    const ProviderScope(
      child: BloodNormsApp(),
    ),
  );
}
