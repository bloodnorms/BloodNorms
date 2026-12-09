// ============================================================================
// BloodNorms | bank_camp_checkin_service.dart
// Blood bank donation camp QR and numeric passcode check-in engine
// ============================================================================

import 'package:flutter/foundation.dart';
import '../../../shared/services/supabase_service.dart';
import '../../donor/services/donor_auth_service.dart';

class BankCampCheckinService {
  static final BankCampCheckinService _instance =
      BankCampCheckinService._internal();
  factory BankCampCheckinService() => _instance;
  BankCampCheckinService._internal();

  /// Check-in an attendee at a donation camp via Supabase RPC only (fail closed if unavailable)
  Future<Map<String, dynamic>> checkInCampAttendee({
    required String campId,
    String? donorId,
    String? phone,
    int units = 1,
  }) async {
    final normalizedPhone = phone != null && phone.trim().isNotEmpty
        ? DonorAuthService.normalizeIndianPhone(phone)
        : null;
    if ((donorId == null || donorId.trim().isEmpty) &&
        normalizedPhone == null) {
      return {
        'ok': false,
        'error': 'Enter a valid 10-digit Indian mobile number or donor ID.',
      };
    }

    final client = SupabaseService().client;
    if (!SupabaseService().isInitialized || client == null) {
      return {
        'ok': false,
        'error': 'Database connection unavailable. Please try again.',
      };
    }

    try {
      final res = await client.rpc(
        'bank_check_in_camp_attendee',
        params: {
          'p_camp_id': campId,
          'p_donor_id': donorId,
          'p_phone': normalizedPhone,
          'p_units_donated': units,
        },
      );
      if (res is Map && res['ok'] == true) {
        return Map<String, dynamic>.from(res);
      }
      final errMsg =
          (res is Map ? res['error']?.toString() : null) ??
          'Unable to verify donor for check-in.';
      return {'ok': false, 'error': errMsg};
    } catch (e) {
      debugPrint('bank_check_in_camp_attendee RPC error: $e');
      return {
        'ok': false,
        'error': 'Check-in failed. Confirm donor registration or try again.',
      };
    }
  }

  /// Get list of checked-in attendees for a camp
  Future<List<Map<String, dynamic>>> getCampAttendees(String campId) async {
    final client = SupabaseService().client;
    if (!SupabaseService().isInitialized || client == null) {
      return [];
    }

    try {
      final res = await client
          .from('camp_signups')
          .select(
            'camp_id, donor_id, checked_in, checked_in_at, donors(first_name, blood_group)',
          )
          .eq('camp_id', campId)
          .eq('checked_in', true);
      return List<Map<String, dynamic>>.from(res as List);
    } catch (e) {
      debugPrint('Error getting camp attendees from Supabase: $e');
      return [];
    }
  }
}
