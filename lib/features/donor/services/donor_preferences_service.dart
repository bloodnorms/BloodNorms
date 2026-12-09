// ============================================================================
// BloodNorms | donor_preferences_service.dart
// Donor location, radius preferences, and away status management
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import 'donor_profile_api_client.dart';

class DonorPreferencesService {
  static final DonorPreferencesService _instance =
      DonorPreferencesService._internal();
  factory DonorPreferencesService() => _instance;
  DonorPreferencesService._internal();

  SupabaseClient? get _client => SupabaseService().client;

  /// Update donor location, geocoded coordinates, and away preferences
  Future<bool> updateDonorLocationPreferences({
    required String donorId,
    required String city,
    required String area,
    required double travelRadiusKm,
    required bool isAway,
    String? awayReason,
  }) async {
    if (donorId.trim().isEmpty) return false;

    final client = _client;
    if (client == null) return false;

    try {
      await client
          .from('donors')
          .update({
            'city': city,
            'area': area,
            'travel_radius_km': travelRadiusKm.toInt(),
            'max_travel_km': travelRadiusKm.toInt(),
            'is_away': isAway,
            'state': isAway ? 'paused' : 'active',
            'away_reason': isAway ? (awayReason ?? 'out_of_station_app') : null,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', donorId);

      if (isAway) {
        DonorProfileApiClient.notifyPauseStatus(donorId: donorId).catchError(
          (_) => const DonorProfileApiResult(ok: false, statusCode: 0),
        );
      }

      final places = await LocationService.searchPlace('$area, $city');
      if (places.isNotEmpty) {
        await client.from('donor_location').upsert({
          'donor_id': donorId,
          'home_lat': places.first.lat,
          'home_lng': places.first.lng,
          'city': city,
          'area': area,
          'max_travel_km': travelRadiusKm.toInt(),
        }, onConflict: 'donor_id');
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('donor_city_$donorId', city);
      await prefs.setString('donor_area_$donorId', area);
      await prefs.setDouble('donor_travel_radius_$donorId', travelRadiusKm);
      await prefs.setBool('donor_is_away_$donorId', isAway);
      if (awayReason != null) {
        await prefs.setString('donor_away_reason_$donorId', awayReason);
      }
      return true;
    } catch (e) {
      debugPrint('updateDonorLocationPreferences error: $e');
      return false;
    }
  }

  /// Read donor location and away preferences
  Future<Map<String, dynamic>> getDonorLocationPreferences(
    String donorId,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final localCity = prefs.getString('donor_city_$donorId');
    final localArea = prefs.getString('donor_area_$donorId');
    final localRadius = prefs.getDouble('donor_travel_radius_$donorId');
    final localIsAway = prefs.getBool('donor_is_away_$donorId');
    final localReason = prefs.getString('donor_away_reason_$donorId');

    if (localCity != null) {
      return {
        'city': localCity,
        'area': localArea ?? '',
        'travel_radius_km': localRadius ?? 10.0,
        'is_away': localIsAway ?? false,
        'away_reason': localReason,
      };
    }

    final client = _client;
    if (client != null) {
      try {
        final res = await client
            .from('donors')
            .select('city, area, travel_radius_km, is_away, away_reason')
            .eq('id', donorId)
            .maybeSingle();
        if (res != null) {
          return {
            'city': res['city']?.toString() ?? '',
            'area': res['area']?.toString() ?? '',
            'travel_radius_km':
                (res['travel_radius_km'] as num?)?.toDouble() ?? 10.0,
            'is_away': res['is_away'] == true,
            'away_reason': res['away_reason']?.toString(),
          };
        }
      } catch (_) {}
    }

    return {
      'city': '',
      'area': '',
      'travel_radius_km': 10.0,
      'is_away': false,
      'away_reason': null,
    };
  }
}
