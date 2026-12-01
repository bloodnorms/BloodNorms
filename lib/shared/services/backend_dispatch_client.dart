// ============================================================================
// BloodNorms | lib/shared/services/backend_dispatch_client.dart
// HTTP trigger client for Vercel Dual-Channel Dispatcher (/api/donor-dispatch)
// ============================================================================

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../constants/app_constants.dart';

class BackendDispatchClient {
  static Uri get _dispatchUri =>
      Uri.parse('${AppConstants.apiBaseUrl}/api/donor-dispatch');

  static Future<Map<String, dynamic>?> _post(Map<String, dynamic> payload) async {
    try {
      final response = await http
          .post(
            _dispatchUri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) return decoded;
      } else {
        debugPrint(
          'BackendDispatchClient HTTP ${response.statusCode}: ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('BackendDispatchClient error: $e');
    }
    return null;
  }

  /// Triggers simultaneous Meta WhatsApp + Twilio Voice calls to matched donors.
  static Future<Map<String, dynamic>?> triggerDispatch(
    String requestId, {
    double radiusKm = 30.0,
  }) =>
      _post({
        'action': 'dispatch',
        'requestId': requestId,
        'radiusKm': radiusKm,
      });

  /// Expands radius and triggers alerts for newly matched Wave 2 donors.
  static Future<Map<String, dynamic>?> triggerWiden(
    String requestId,
    double radiusKm,
  ) =>
      _post({
        'action': 'widen',
        'requestId': requestId,
        'radiusKm': radiusKm,
      });

  /// Cancels any active/ringing donor phone calls when request closes.
  static Future<void> triggerStop(String requestId) async {
    await _post({
      'action': 'stop',
      'requestId': requestId,
    });
  }

  /// Syncs in-app donor acceptance so active ringing phone call cancels & requester gets WhatsApp update.
  static Future<void> triggerAcceptSync(String requestId, String donorId) async {
    await _post({
      'action': 'sync_accept',
      'requestId': requestId,
      'donorId': donorId,
    });
  }
}
