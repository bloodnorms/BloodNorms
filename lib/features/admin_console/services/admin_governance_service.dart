// ============================================================================
// BloodNorms | admin_governance_service.dart
// Four-Eyes Approval Matrix, Step-Up Verification, Sessions & Break-Glass
// ============================================================================

import 'package:flutter/foundation.dart';
import '../../../shared/services/supabase_service.dart';
import 'admin_step_up_service.dart';

export 'admin_step_up_service.dart';

class AdminGovernanceService {
  static final AdminGovernanceService _instance =
      AdminGovernanceService._internal();
  factory AdminGovernanceService() => _instance;
  AdminGovernanceService._internal();

  /// Submit a four-eyes approval request for sensitive operational actions
  Future<Map<String, dynamic>> submitApprovalRequest({
    required String actionType,
    String? targetEntity,
    String? targetId,
    required Map<String, dynamic> diffPayload,
    required String reason,
    String? makerId,
  }) async {
    final client = SupabaseService().client;
    if (!SupabaseService().isInitialized || client == null) {
      return {
        'ok': false,
        'error': 'Database unavailable. Cannot submit governance approval.',
      };
    }

    try {
      final res = await client.rpc(
        'submit_approval_request',
        params: {
          'p_action_type': actionType,
          'p_target_entity': targetEntity,
          'p_target_id': targetId,
          'p_diff_payload': diffPayload,
          'p_reason': reason,
        },
      );
      if (res != null) {
        return {
          'ok': true,
          'id': res.toString(),
          'action_type': actionType,
          'target_entity': targetEntity ?? 'general',
          'target_id': targetId ?? 'system',
          'diff_payload': diffPayload,
          'reason': reason,
          'status': 'pending',
        };
      }
    } catch (e) {
      debugPrint('submit_approval_request RPC error: $e');
    }

    return {'ok': false, 'error': 'Approval submission failed.'};
  }

  /// Get list of approval requests from Supabase (no fake demo items)
  Future<List<Map<String, dynamic>>> getApprovalRequests({
    String status = 'pending',
  }) async {
    final List<Map<String, dynamic>> results = [];
    final client = SupabaseService().client;
    if (!SupabaseService().isInitialized || client == null) {
      return results;
    }

    try {
      final res = await client
          .from('approval_requests')
          .select()
          .order('created_at', ascending: false);
      final list = res as List;
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          if (status == 'all' || item['status'] == status) {
            results.add(item);
          }
        }
      }
    } catch (e) {
      debugPrint('getApprovalRequests error: $e');
    }

    return results;
  }

  /// Decide on an approval request via server RPC (enforces maker <> checker in Postgres)
  Future<Map<String, dynamic>> decideApprovalRequest({
    required String requestId,
    required bool approve,
    String? note,
    String? currentUserId,
  }) async {
    final decision = approve ? 'approved' : 'rejected';
    final client = SupabaseService().client;
    if (!SupabaseService().isInitialized || client == null) {
      return {
        'ok': false,
        'error': 'Database connection required to decide approvals.',
      };
    }

    try {
      final res = await client.rpc(
        'decide_approval_request',
        params: {
          'p_request_id': requestId,
          'p_decision': decision,
          'p_note': note,
        },
      );
      if (res is Map) {
        return Map<String, dynamic>.from(res);
      }
    } catch (e) {
      debugPrint('decide_approval_request RPC error: $e');
      return {
        'ok': false,
        'error': 'Decision failed or blocked by four-eyes / permission check.',
      };
    }

    return {'ok': false, 'error': 'Unexpected approval RPC response.'};
  }

  /// Step-Up Re-Authentication verification (TOTP valid for 5 mins)
  Future<bool> verifyStepUpCode(String totpCode) =>
      AdminStepUpSecurityService().verifyStepUpCode(totpCode);

  /// Check if user has active valid step-up authorization (within 5 minutes)
  Future<bool> hasActiveStepUp() =>
      AdminStepUpSecurityService().hasActiveStepUp();

  /// Get active administrator sessions
  Future<List<Map<String, dynamic>>> getActiveAdminSessions() =>
      AdminStepUpSecurityService().getActiveAdminSessions();

  /// Revoke an active admin session remotely
  Future<bool> revokeAdminSession(String sessionId) =>
      AdminStepUpSecurityService().revokeAdminSession(sessionId);

  /// Request temporary Break-Glass elevation (max 2 hours, mandatory reason)
  Future<Map<String, dynamic>> requestBreakGlassElevation({
    required String reason,
  }) => AdminStepUpSecurityService().requestBreakGlassElevation(reason: reason);
}
