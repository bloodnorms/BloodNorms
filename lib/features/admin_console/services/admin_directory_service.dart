// ============================================================================
// BloodNorms | admin_directory_service.dart
// Healthcare Directory, Community Partners & Requester Profiles
// ============================================================================

import 'package:flutter/foundation.dart';
import '../../../shared/services/supabase_service.dart';
import 'admin_partner_service.dart';
import 'admin_safety_eval_service.dart';

export 'admin_partner_service.dart';
export 'admin_safety_eval_service.dart';

class AdminDirectoryService {
  static final AdminDirectoryService _instance =
      AdminDirectoryService._internal();
  factory AdminDirectoryService() => _instance;
  AdminDirectoryService._internal();

  /// Get verified hospitals with GPS coordinates
  Future<List<Map<String, dynamic>>> getHospitals() async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        final res = await client.from('hospitals').select().order('name');
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getHospitals error: $e');
      }
    }
    return [];
  }

  /// Get AI voice prompt versions
  Future<List<Map<String, dynamic>>> getAIPromptVersions() =>
      AdminSafetyEvalService().getAIPromptVersions();

  /// Run 60-dialogue synthetic AI evaluation suite
  Future<Map<String, dynamic>> runAIEvaluationSuite({
    required String promptVersionId,
  }) =>
      AdminSafetyEvalService().runAIEvaluationSuite(
        promptVersionId: promptVersionId,
      );

  /// Get safety incidents desk tickets
  Future<List<Map<String, dynamic>>> getSafetyIncidents() =>
      AdminSafetyEvalService().getSafetyIncidents();

  /// Get DPDP compliance requests
  Future<List<Map<String, dynamic>>> getDPDPRequests() =>
      AdminSafetyEvalService().getDPDPRequests();

  /// Get registered community partners
  Future<List<Map<String, dynamic>>> getCommunityPartners() =>
      AdminPartnerService().getCommunityPartners();

  /// Get requester profiles with abuse indicators
  Future<List<Map<String, dynamic>>> getRequesterProfiles() async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        final res = await client
            .from('requester_profiles')
            .select()
            .order('total_requests', ascending: false);
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getRequesterProfiles error: $e');
      }
    }
    return [];
  }

  /// Set requester block status (returns true only when DB write succeeds)
  Future<bool> setRequesterBlockStatus({
    required String phone,
    required bool isBlocked,
    String? reason,
  }) async {
    final client = SupabaseService().client;
    if (!SupabaseService().isInitialized || client == null) {
      return false;
    }

    try {
      await client.from('requester_profiles').upsert({
        'phone': phone,
        'is_blocked': isBlocked,
        'blocked_reason': reason,
        'blocked_at': isBlocked ? DateTime.now().toIso8601String() : null,
        'updated_at': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('setRequesterBlockStatus error: $e');
      return false;
    }
  }
}
