// ============================================================================
// BloodNorms | admin_export_service.dart
// Multi-Tier Data Export Engine with CSV Injection Sanitization & Watermarking
// ============================================================================

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../shared/services/supabase_service.dart';

class AdminExportService {
  static final AdminExportService _instance = AdminExportService._internal();
  factory AdminExportService() => _instance;
  AdminExportService._internal();

  /// Sanitize cell content to prevent CSV formula injection (=, +, -, @, tab, cr)
  /// and wrap in RFC-4180 quotes when delimiters or quotes are present.
  String sanitizeCsvCell(String input) {
    if (input.isEmpty) return '';
    String safe = input;
    final firstChar = safe[0];
    if (firstChar == '=' ||
        firstChar == '+' ||
        firstChar == '-' ||
        firstChar == '@' ||
        firstChar == '\t' ||
        firstChar == '\r') {
      safe = "'$safe";
    }
    if (safe.contains(',') ||
        safe.contains('"') ||
        safe.contains('\n') ||
        safe.contains('\r')) {
      return '"${safe.replaceAll('"', '""')}"';
    }
    return safe;
  }

  /// Create a new data export (enforces Four-Eyes approval check for Tier 3)
  Future<Map<String, dynamic>> createDataExport({
    required String entityType,
    required String tier,
    required String format,
    required String reason,
    int rowCount = 0,
    Map<String, dynamic>? filterParams,
    String? approvalId,
  }) async {
    if ((tier == 'tier_3_identifiers' || tier == '3') && approvalId == null) {
      return {
        'ok': false,
        'reason':
            'Tier 3 (Identifiable data) mandates Four-Eyes approval before generation.',
      };
    }

    final client = SupabaseService().client;
    if (!SupabaseService().isInitialized || client == null) {
      return {
        'ok': false,
        'reason': 'Database unavailable for audited data export.',
      };
    }

    try {
      final res = await client.rpc(
        'create_data_export',
        params: {
          'p_entity_type': entityType,
          'p_tier': tier,
          'p_format': format,
          'p_reason': reason,
          'p_row_count': rowCount,
          'p_filter': filterParams ?? {},
          'p_approval_id': approvalId,
        },
      );
      if (res is Map) {
        final mapped = Map<String, dynamic>.from(res);
        if (mapped['ok'] == true) {
          try {
            final prefs = await SharedPreferences.getInstance();
            final cached = prefs.getString('local_exports_cache');
            List list = cached != null ? jsonDecode(cached) as List : [];
            list.insert(0, mapped);
            await prefs.setString(
              'local_exports_cache',
              jsonEncode(list.take(20).toList()),
            );
          } catch (_) {}
        }
        return mapped;
      }
    } catch (e) {
      debugPrint('createDataExport error: $e');
      return {'ok': false, 'reason': 'Export RPC failed or unauthorized.'};
    }

    return {'ok': false, 'reason': 'Unable to create data export.'};
  }

  /// Get recent data exports history (real DB records only)
  Future<List<Map<String, dynamic>>> getDataExports() async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        final res = await client
            .from('data_exports')
            .select()
            .order('created_at', ascending: false)
            .limit(20);
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getDataExports error: $e');
      }
    }

    return [];
  }
}
