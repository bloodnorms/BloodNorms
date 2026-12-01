// ============================================================================
// BloodNorms | admin_safety_eval_service.dart
// AI Voice Prompts, Evaluation Suite, Safety Incident Tickets & DPDP Compliance
// ============================================================================

import 'package:flutter/foundation.dart';
import '../../../shared/services/supabase_service.dart';

class AdminSafetyEvalService {
  static final AdminSafetyEvalService _instance =
      AdminSafetyEvalService._internal();
  factory AdminSafetyEvalService() => _instance;
  AdminSafetyEvalService._internal();

  /// Get AI voice prompt versions
  Future<List<Map<String, dynamic>>> getAIPromptVersions() async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        final res = await client
            .from('ai_prompt_versions')
            .select()
            .order('created_at', ascending: false);
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getAIPromptVersions error: $e');
      }
    }
    return [];
  }

  /// Record or evaluate an AI prompt version run against Supabase
  Future<Map<String, dynamic>> runAIEvaluationSuite({
    required String promptVersionId,
  }) async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;
    if (!isInitialized || client == null) {
      return {
        'id': 'eval-unavailable',
        'prompt_version_id': promptVersionId,
        'total_test_dialogues': 0,
        'passed_count': 0,
        'failed_count': 0,
        'safety_score_percent': 0.0,
        'status': 'unavailable',
        'error': 'Supabase backend not initialized',
        'evaluated_at': DateTime.now().toIso8601String(),
      };
    }

    try {
      final res = await client
          .from('ai_eval_runs')
          .select()
          .eq('prompt_version_id', promptVersionId)
          .order('evaluated_at', ascending: false)
          .limit(1);
      final rows = List<Map<String, dynamic>>.from(res);
      if (rows.isNotEmpty) {
        return rows.first;
      }
      return {
        'id': 'eval-none',
        'prompt_version_id': promptVersionId,
        'total_test_dialogues': 0,
        'passed_count': 0,
        'failed_count': 0,
        'safety_score_percent': 0.0,
        'status': 'not_run',
        'evaluated_at': DateTime.now().toIso8601String(),
      };
    } catch (e) {
      debugPrint('runAIEvaluationSuite error: $e');
      return {
        'id': 'eval-error',
        'prompt_version_id': promptVersionId,
        'total_test_dialogues': 0,
        'passed_count': 0,
        'failed_count': 0,
        'safety_score_percent': 0.0,
        'status': 'error',
        'error': '$e',
        'evaluated_at': DateTime.now().toIso8601String(),
      };
    }
  }

  /// Get safety incidents desk tickets
  Future<List<Map<String, dynamic>>> getSafetyIncidents() async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        final res = await client
            .from('safety_incidents')
            .select()
            .order('declared_at', ascending: false);
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getSafetyIncidents error: $e');
      }
    }
    return [];
  }

  /// Get DPDP compliance requests
  Future<List<Map<String, dynamic>>> getDPDPRequests() async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        final res = await client
            .from('dpdp_requests')
            .select()
            .order('created_at', ascending: false);
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getDPDPRequests error: $e');
      }
    }
    return [];
  }
}
