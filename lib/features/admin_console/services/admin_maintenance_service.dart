// ============================================================================
// BloodNorms | admin_maintenance_service.dart
// Scoped Maintenance Mode, Dynamic Policy Switches & Window Management
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../shared/services/supabase_service.dart';

class AdminMaintenanceService {
  static final AdminMaintenanceService _instance =
      AdminMaintenanceService._internal();
  factory AdminMaintenanceService() => _instance;
  AdminMaintenanceService._internal();

  /// Check maintenance status for a specific scope (web, donor, bank, public, etc.)
  Future<Map<String, dynamic>> checkMaintenanceStatus({
    required String scope,
    String? identifier,
  }) async {
    final client = SupabaseService().client;
    if (SupabaseService().isInitialized && client != null) {
      try {
        final res = await client.rpc(
          'check_maintenance_status',
          params: {'p_scope': scope, 'p_identifier': identifier},
        );
        if (res is Map) {
          return Map<String, dynamic>.from(res);
        }
      } catch (e) {
        debugPrint('checkMaintenanceStatus error: $e');
      }
    }

    return {
      'active': false,
      'is_maintenance': false,
      'bypassed': false,
      'scope': scope,
      'policy': 'continue_active',
    };
  }

  /// Get list of maintenance windows from Supabase
  Future<List<Map<String, dynamic>>> getMaintenanceWindows() async {
    final client = SupabaseService().client;
    if (SupabaseService().isInitialized && client != null) {
      try {
        final res = await client
            .from('maintenance_windows')
            .select()
            .order('created_at', ascending: false)
            .limit(20);
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getMaintenanceWindows error: $e');
      }
    }
    return [];
  }

  /// Activate or deactivate maintenance mode with scopes, policy, and audit logging
  Future<Map<String, dynamic>> setMaintenanceMode({
    required bool active,
    List<String>? scopes,
    String policy = 'continue_active',
    String reason = 'Scheduled maintenance window',
    int durationMinutes = 60,
    Map<String, dynamic>? bypassAllowlist,
  }) async {
    final effectiveScopes =
        scopes ??
        ['web', 'donor', 'bank', 'public', 'whatsapp', 'phone', 'api'];

    final client = SupabaseService().client;
    if (!SupabaseService().isInitialized || client == null) {
      return {'ok': false, 'error': 'Database connection required.'};
    }

    try {
      final res = await client.rpc(
        'set_maintenance_mode',
        params: {
          'p_active': active,
          'p_scopes': effectiveScopes,
          'p_policy': policy,
          'p_reason': reason,
          'p_duration_minutes': durationMinutes,
          'p_bypass_allowlist':
              bypassAllowlist ?? {'phones': [], 'admin_ids': [], 'ips': []},
        },
      );
      if (res is Map) {
        final mapped = Map<String, dynamic>.from(res);
        if (mapped['ok'] == true) {
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setBool('pref_maintenance_active', active);
            await prefs.setStringList(
              'pref_maintenance_scopes',
              effectiveScopes,
            );
          } catch (_) {}
        }
        return mapped;
      }
    } catch (e) {
      debugPrint('setMaintenanceMode error: $e');
    }

    return {'ok': false, 'error': 'Unable to update maintenance mode.'};
  }

  /// Extend active maintenance window
  Future<Map<String, dynamic>> extendMaintenanceWindow({
    required String windowId,
    required int additionalMinutes,
    String reason = 'Additional migration verification required',
  }) async {
    final client = SupabaseService().client;
    if (!SupabaseService().isInitialized || client == null) {
      return {'ok': false, 'error': 'Database connection required.'};
    }

    try {
      final res = await client.rpc(
        'extend_maintenance_window',
        params: {
          'p_window_id': windowId,
          'p_additional_minutes': additionalMinutes,
          'p_reason': reason,
        },
      );
      if (res is Map) {
        return Map<String, dynamic>.from(res);
      }
    } catch (e) {
      debugPrint('extendMaintenanceWindow error: $e');
    }
    return {'ok': false, 'error': 'Unable to extend maintenance window.'};
  }

  /// Helper to check if global maintenance mode is active
  Future<bool> isMaintenanceActive() async {
    final status = await checkMaintenanceStatus(scope: 'web');
    return status['active'] == true || status['is_maintenance'] == true;
  }
}
