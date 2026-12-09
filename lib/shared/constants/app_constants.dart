// ============================================================================
// BloodNorms | app_constants.dart
// Product name, clinical rules constants, & Pan-India configuration
// ============================================================================

import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  static const String appName = 'BloodNorms';
  static const String brandLogoAsset = 'assets/branding/EMGNCY.png';
  static const String coverageLabel = 'Pan-India Emergency Network';
  static const String defaultCity = 'India';
  static const String supportPhone = '+919849497911';
  static const String supportPhoneDisplay = '+91 98494 97911';
  static const String twilioVoicePhone = '+15703881774';
  static const String whatsappBotPhone = '919052493747';
  static const String whatsappBotDisplay = '+91 90524 93747';
  static const String ambulanceEmergency = '108';
  static const String defaultApiBaseUrl = 'https://bloodnorms.vercel.app';

  static String get apiBaseUrl {
    const defineUrl = String.fromEnvironment(
      'BLOODNORMS_API_URL',
      defaultValue: '',
    );
    final envUrl = dotenv.isInitialized
        ? dotenv.env['BLOODNORMS_API_URL']?.trim()
        : null;
    final raw = (envUrl != null && envUrl.isNotEmpty)
        ? envUrl
        : (defineUrl.isNotEmpty ? defineUrl : defaultApiBaseUrl);
    return raw.replaceAll(RegExp(r'/+$'), '');
  }

  // Rule BR-01: Donor age and weight
  static const int minDonorAge = 18;
  static const int maxDonorAge = 65;
  static const double minDonorWeightKg = 45.0;

  // Rule BR-02: No mandatory post-acceptance waiting lockout between consecutive requests
  static const int maleCoolingMonths = 0;
  static const int femaleCoolingMonths = 0;

  // Rule BR-03: Donor fatigue limits (consecutive requests permitted anytime)
  static const int minHoursBetweenRequests = 0;
  static const int maxRequestsIn7Days = 999;
  static const int defaultMonthlyCap = 999;

  // Rule BR-05: Wave contact multiplier and caps
  static const int contactMultiplier = 3;
  static const int maxContactsPerRequest = 30;

  // Rule BR-16: Requester limits
  static const int maxRequestsPerDay = 3;

  // India geographical bounding box
  static const double minIndiaLat = 6.0;
  static const double maxIndiaLat = 38.0;
  static const double minIndiaLng = 68.0;
  static const double maxIndiaLng = 98.0;

  // Geographic center of India (initial map frame before live GPS / user search)
  static const double defaultLat = 20.5937;
  static const double defaultLng = 78.9629;

  // Supabase defaults (overridden via .env)
  static const String defaultSupabaseUrl =
      'https://ixrborkhofxlxbedpang.supabase.co';
  static const String defaultSupabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Iml4cmJvcmtob2Z4bHhiZWRwYW5nIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTM5NzM0MTQsImV4cCI6MjEwOTU0OTQxNH0.sig0Idv5G5lbHK0bv7C5GHCkPRo2RZaxaZy39rR_8eI';
}
