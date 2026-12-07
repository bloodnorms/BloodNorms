// ============================================================================
// BloodNorms | lib/features/donor/services/donor_profile_api_client.dart
// HTTP Client for Phone-Verified Self-Service Donor Profile Portal (/api/donor-profile)
// ============================================================================

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../shared/constants/app_constants.dart';

class DonorProfileApiResult {
  final bool ok;
  final int statusCode;
  final String? error;
  final String? code;
  final Map<String, dynamic> data;

  const DonorProfileApiResult({
    required this.ok,
    required this.statusCode,
    this.error,
    this.code,
    this.data = const {},
  });
}

class DonorProfileApiClient {
  static Uri get _endpoint =>
      Uri.parse('${AppConstants.apiBaseUrl}/api/donor-profile');

  static Future<DonorProfileApiResult> _post(Map<String, dynamic> payload) async {
    try {
      final response = await http
          .post(
            _endpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));

      Map<String, dynamic> decoded = {};
      try {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) decoded = raw;
      } catch (_) {}

      final ok = response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decoded['ok'] == true;
      return DonorProfileApiResult(
        ok: ok,
        statusCode: response.statusCode,
        error: decoded['error']?.toString(),
        code: decoded['code']?.toString(),
        data: decoded,
      );
    } catch (e) {
      debugPrint('DonorProfileApiClient error: $e');
      return const DonorProfileApiResult(
        ok: false,
        statusCode: 0,
        error: 'Network error communicating with BloodNorms server. Please try again.',
      );
    }
  }

  static Future<DonorProfileApiResult> sendOtp(String phone) => _post({
        'action': 'send_otp',
        'phone': phone.trim(),
      });

  static Future<DonorProfileApiResult> verifyOtp({
    required String phone,
    required String otp,
  }) =>
      _post({
        'action': 'verify_otp',
        'phone': phone.trim(),
        'otp': otp.trim(),
      });

  static Future<DonorProfileApiResult> saveProfile({
    required String token,
    required Map<String, dynamic> updates,
  }) =>
      _post({
        'action': 'save_profile',
        'token': token,
        'updates': updates,
      });

  static Future<DonorProfileApiResult> notifyPauseStatus({
    required String donorId,
    int? pauseDays,
  }) =>
      _post({
        'action': 'notify_pause_status',
        'donorId': donorId,
        if (pauseDays != null) 'pauseDays': pauseDays,
      });

  static Future<DonorProfileApiResult> staffSendOtp(String phone) => _post({
        'action': 'staff_send_otp',
        'phone': phone.trim(),
      });

  static Future<DonorProfileApiResult> staffVerifyOtp({
    required String phone,
    required String otp,
  }) =>
      _post({
        'action': 'staff_verify_otp',
        'phone': phone.trim(),
        'otp': otp.trim(),
      });

  static Future<DonorProfileApiResult> staffCheckSession({
    required String token,
    required String requiredRole,
  }) =>
      _post({
        'action': 'staff_check_session',
        'token': token,
        'requiredRole': requiredRole,
      });
}
