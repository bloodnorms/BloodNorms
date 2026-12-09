// ============================================================================
// BloodNorms | admin_cost_ledger_service.dart
// Telecom, LLM & Meta Cloud API Cost Ledgers, Itemized Rates & Spend Summary
// ============================================================================

import 'package:flutter/foundation.dart';
import '../../../shared/services/supabase_service.dart';

class AdminCostLedgerService {
  static final AdminCostLedgerService _instance =
      AdminCostLedgerService._internal();
  factory AdminCostLedgerService() => _instance;
  AdminCostLedgerService._internal();

  /// Get current service cost rate cards in INR
  Future<List<Map<String, dynamic>>> getCostRateCards() async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        final res = await client
            .from('cost_rate_cards')
            .select()
            .order('service_name');
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getCostRateCards error: $e');
      }
    }

    return [];
  }

  /// Record cost event attributed to an emergency request
  Future<Map<String, dynamic>> recordCostEvent({
    required String requestId,
    required String serviceName,
    double units = 1.0,
    Map<String, dynamic>? meta,
  }) async {
    final client = SupabaseService().client;
    if (!SupabaseService().isInitialized || client == null) {
      return {'ok': false, 'error': 'Supabase unavailable'};
    }

    try {
      final res = await client.rpc(
        'record_cost_event',
        params: {
          'p_request_id': requestId,
          'p_service_name': serviceName,
          'p_units': units,
          'p_meta': meta ?? {},
        },
      );
      if (res is Map) {
        return Map<String, dynamic>.from(res);
      }
    } catch (e) {
      debugPrint('recordCostEvent error: $e');
    }

    return {'ok': false, 'error': 'Unable to record cost event'};
  }

  /// Get daily spend summary with breakdown by channel in INR
  Future<Map<String, dynamic>> getDailySpendSummary({DateTime? date}) async {
    final target = date ?? DateTime.now();
    final dateStr = target.toIso8601String().substring(0, 10);
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        final res = await client.rpc(
          'get_daily_spend_summary',
          params: {'p_target_date': dateStr},
        );
        if (res is Map) {
          return Map<String, dynamic>.from(res);
        }
      } catch (e) {
        debugPrint('getDailySpendSummary error: $e');
      }
    }

    return {
      'target_date': dateStr,
      'total_spend_inr': 0.0,
      'breakdown': const <Map<String, dynamic>>[],
    };
  }
}
