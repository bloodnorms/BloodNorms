// ============================================================================
// BloodNorms | donor_service.dart
// Donor operations: registration, account management, and directory queries
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/models/request_alert_model.dart';
import '../../../shared/services/supabase_service.dart';
import 'donor_alert_service.dart';
import 'donor_auth_service.dart';
import 'donor_preferences_service.dart';
import 'donor_profile_api_client.dart';

class DonorService {
  static final DonorService _instance = DonorService._internal();
  factory DonorService() => _instance;
  DonorService._internal();

  SupabaseClient? get _client => SupabaseService().client;

  /// Register donor profile into Supabase
  Future<String?> registerDonor({
    required String fullName,
    required String phone,
    required String bloodGroup,
    required String gender,
    required DateTime dob,
    required double weightKg,
    required double lat,
    required double lng,
    String? area,
    String? city,
    String? email,
    bool plateletsOk = true,
    bool healthClear = true,
    Map<String, dynamic>? healthAnswers,
    bool consentsAccepted = true,
    int travelLimitKm = 10,
  }) async {
    String formattedPhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (!formattedPhone.startsWith('+')) {
      if (formattedPhone.length == 11 && formattedPhone.startsWith('0')) {
        formattedPhone = '+91${formattedPhone.substring(1)}';
      } else if (formattedPhone.length == 10) {
        formattedPhone = '+91$formattedPhone';
      } else if (formattedPhone.startsWith('91') &&
          formattedPhone.length == 12) {
        formattedPhone = '+$formattedPhone';
      }
    }
    final waDigits = formattedPhone.replaceAll(RegExp(r'[^0-9]'), '');

    final client = _client;
    if (client != null) {
      try {
        final donorRes = await client
            .from('donors')
            .insert({
              'full_name': fullName,
              'first_name': fullName.split(' ').first,
              'phone': formattedPhone,
              'whatsapp_number': waDigits,
              if (email != null && email.trim().isNotEmpty)
                'email': email.trim(),
              'blood_group': bloodGroup,
              'gender': gender.toLowerCase(),
              'dob':
                  '${dob.year}-${dob.month.toString().padLeft(2, '0')}-${dob.day.toString().padLeft(2, '0')}',
              'weight_kg': weightKg,
              'platelets_ok': plateletsOk,
              'health_clear': healthClear,
              'health_answers': healthAnswers ?? <String, dynamic>{},
              'consents_accepted': consentsAccepted,
              'consents_json': {
                'charter_6_points': consentsAccepted,
                'channel': 'web',
                'accepted_at': DateTime.now().toIso8601String(),
              },
              'city': city ?? AppConstants.defaultCity,
              'area': area ?? '',
              'travel_radius_km': travelLimitKm,
              'max_travel_km': travelLimitKm,
              'is_away': !healthClear,
              'state': healthClear ? 'active' : 'paused',
              'registered_via': 'web',
              'trust_level': 1,
            })
            .select('id')
            .single();

        final donorId = donorRes['id']?.toString();
        if (donorId != null) {
          await client.from('donor_location').insert({
            'donor_id': donorId,
            'home_lat': lat,
            'home_lng': lng,
            'area': area ?? '',
            'city': city ?? AppConstants.defaultCity,
            'max_travel_km': travelLimitKm,
          });
          return donorId;
        }
      } catch (e) {
        debugPrint('registerDonor error: $e');
        rethrow;
      }
    }
    return null;
  }

  /// Get live emergency alerts for donor
  Future<List<RequestAlertModel>> getDonorAlerts({
    String? bloodGroup,
    double? lat,
    double? lng,
    double? maxRadiusKm,
    String? donorId,
    String? excludePhone,
  }) => DonorAlertService().getDonorAlerts(
    bloodGroup: bloodGroup,
    lat: lat,
    lng: lng,
    maxRadiusKm: maxRadiusKm,
    donorId: donorId,
    excludePhone: excludePhone,
  );

  /// Accept emergency donor alert
  Future<String?> acceptDonorAlert({
    required String requestId,
    required String donorId,
  }) => DonorAlertService().acceptDonorAlert(
    requestId: requestId,
    donorId: donorId,
  );

  /// Get past donation history
  Future<List<Map<String, dynamic>>> getDonorPastHistory(String donorId) =>
      DonorAlertService().getDonorPastHistory(donorId);

  /// Check whether a 10-digit Indian mobile number is already registered (no PII leaked)
  Future<bool> isPhoneRegistered(String rawPhone) async {
    final tail10 = DonorAuthService.extractValidIndianTail10(rawPhone);
    if (tail10 == null) return false;
    final client = _client;
    if (client == null) return false;
    try {
      final row = await client
          .from('donors')
          .select('id')
          .or('phone.ilike.*$tail10*,whatsapp_number.ilike.*$tail10*')
          .limit(1)
          .maybeSingle();
      return row != null;
    } catch (e) {
      debugPrint('isPhoneRegistered error: $e');
      return false;
    }
  }

  /// Find an already-registered donor by 10-digit Indian mobile / WhatsApp number
  Future<Map<String, dynamic>?> findDonorByPhone(String rawPhone) async {
    final tail10 = DonorAuthService.extractValidIndianTail10(rawPhone);
    if (tail10 == null) return null;
    final client = _client;
    if (client == null) return null;
    try {
      return await client
          .from('donors')
          .select('id, phone, state')
          .or('phone.ilike.*$tail10*,whatsapp_number.ilike.*$tail10*')
          .limit(1)
          .maybeSingle();
    } catch (e) {
      debugPrint('findDonorByPhone error: $e');
      return null;
    }
  }

  /// Get single donor profile by ID
  Future<Map<String, dynamic>?> getDonor(String donorId) async {
    final client = _client;
    if (client != null) {
      try {
        return await client
            .from('donors')
            .select('*, donor_location(*)')
            .eq('id', donorId)
            .maybeSingle();
      } catch (e) {
        debugPrint('getDonor error: $e');
      }
    }
    return null;
  }

  /// Get live donors list from Supabase
  Future<List<Map<String, dynamic>>> getAllDonors() async {
    final client = _client;
    if (client != null) {
      try {
        final res = await client
            .from('donors')
            .select(
              'id, full_name, phone, blood_group, state, donations_count, travel_radius_km, city, created_at',
            )
            .order('created_at', ascending: false)
            .limit(50);
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getAllDonors error: $e');
      }
    }
    return [];
  }

  /// Get donors expected at blood banks
  Future<List<Map<String, dynamic>>> getExpectedDonors() async {
    final client = _client;
    if (client != null) {
      try {
        final res = await client
            .from('request_contacts')
            .select(
              'id, request_id, status, donation_code, ring_km, created_at, donors(first_name, full_name, blood_group, phone)',
            )
            .inFilter('status', ['accepted', 'dispatched'])
            .order('created_at', ascending: false);
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getExpectedDonors error: $e');
      }
    }
    return [];
  }

  /// Update donor active / paused state across both `state` and `is_away`, and send WhatsApp encouragement when paused
  Future<bool> updateDonorState(
    String donorId,
    String state, {
    int? pauseDays,
  }) async {
    final isPaused = state.toLowerCase() == 'paused';
    String? pausedUntilIso;
    if (isPaused && pauseDays != null && pauseDays > 0) {
      final until = DateTime.now().add(Duration(days: pauseDays));
      pausedUntilIso =
          '${until.year.toString().padLeft(4, '0')}-${until.month.toString().padLeft(2, '0')}-${until.day.toString().padLeft(2, '0')}';
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('donor_is_away_$donorId', isPaused);
    } catch (_) {}

    final client = _client;
    if (client != null) {
      try {
        await client
            .from('donors')
            .update({
              'state': state,
              'is_away': isPaused,
              'away_reason': isPaused
                  ? (pauseDays != null
                        ? 'paused_${pauseDays}d_app${pausedUntilIso != null ? '|until:$pausedUntilIso' : ''}'
                        : 'donor_paused_app')
                  : null,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', donorId);

        if (isPaused) {
          DonorProfileApiClient.notifyPauseStatus(
            donorId: donorId,
            pauseDays: pauseDays,
          ).catchError(
            (_) => const DonorProfileApiResult(ok: false, statusCode: 0),
          );
        }
        return true;
      } catch (e) {
        debugPrint('updateDonorState error: $e');
      }
    }
    return false;
  }

  /// Delete donor account (DPDP compliance)
  Future<bool> deleteDonor(String donorId) async {
    final client = _client;
    if (client != null) {
      try {
        await client.from('donor_location').delete().eq('donor_id', donorId);
        await client.from('camp_signups').delete().eq('donor_id', donorId);
        await client.from('donors').delete().eq('id', donorId);
        return true;
      } catch (e) {
        debugPrint('deleteDonor error: $e');
      }
    }
    return false;
  }

  /// Update donor location and away preferences
  Future<bool> updateDonorLocationPreferences({
    required String donorId,
    required String city,
    required String area,
    required double travelRadiusKm,
    required bool isAway,
    String? awayReason,
  }) => DonorPreferencesService().updateDonorLocationPreferences(
    donorId: donorId,
    city: city,
    area: area,
    travelRadiusKm: travelRadiusKm,
    isAway: isAway,
    awayReason: awayReason,
  );

  /// Read donor location and away preferences
  Future<Map<String, dynamic>> getDonorLocationPreferences(String donorId) =>
      DonorPreferencesService().getDonorLocationPreferences(donorId);
}
