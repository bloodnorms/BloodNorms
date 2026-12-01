// ============================================================================
// BloodNorms | admin_partner_service.dart
// Registered Community Partners Directory (Red Cross, Rotary, Lions, NSS)
// ============================================================================

import 'package:flutter/foundation.dart';
import '../../../shared/services/supabase_service.dart';

class AdminPartnerService {
  static final AdminPartnerService _instance =
      AdminPartnerService._internal();
  factory AdminPartnerService() => _instance;
  AdminPartnerService._internal();

  /// Get registered community partners
  Future<List<Map<String, dynamic>>> getCommunityPartners() async {
    final client = SupabaseService().client;
    final isInitialized = SupabaseService().isInitialized;

    if (isInitialized && client != null) {
      try {
        final res = await client.from('partners').select().order('name');
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getCommunityPartners error: $e');
      }
    }
    return [];
  }
}
