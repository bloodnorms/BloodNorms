// ============================================================================
// BloodNorms | donor_onboarding_service.dart
// Registration and real geocoded location persistence for donor onboarding flow
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';

class DonorOnboardingService {
  static Future<String?> registerAndPersist({
    required String fullName,
    required String phone,
    required BloodGroup bloodGroup,
    required double weightKg,
    required String city,
    required String area,
    required int travelLimitKm,
    String gender = 'male',
    int age = 25,
    String? email,
    bool plateletsOk = true,
    bool healthClear = true,
    Map<String, dynamic>? healthAnswers,
    bool consentsAccepted = true,
    double? lat,
    double? lng,
  }) async {
    final chosenCity = city.trim().isEmpty ? AppConstants.defaultCity : city.trim();
    final chosenArea = area.trim().isEmpty ? chosenCity : area.trim();
    final safeAge = age.clamp(18, 65);
    double dLat = lat ?? AppConstants.defaultLat;
    double dLng = lng ?? AppConstants.defaultLng;

    if (lat == null || lng == null) {
      try {
        final query = chosenArea == chosenCity ? chosenCity : '$chosenArea, $chosenCity';
        final places = await LocationService.searchPlace(query);
        if (places.isNotEmpty) {
          dLat = places.first.lat;
          dLng = places.first.lng;
        }
      } catch (_) {}
    }

    try {
      final donorId = await SupabaseService().registerDonor(
        fullName: fullName.trim(),
        phone: phone.trim(),
        bloodGroup: bloodGroup.label,
        gender: gender.toLowerCase(),
        dob: DateTime(DateTime.now().year - safeAge, 6, 15),
        weightKg: weightKg,
        lat: dLat,
        lng: dLng,
        area: chosenArea,
        city: chosenCity,
        email: email,
        plateletsOk: plateletsOk,
        healthClear: healthClear,
        healthAnswers: healthAnswers,
        consentsAccepted: consentsAccepted,
        travelLimitKm: travelLimitKm,
      );

      if (donorId == null || donorId.isEmpty) return null;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('current_donor_id', donorId);
      await prefs.setString('current_donor_name', fullName.trim());
      await prefs.setString('current_donor_phone', phone.trim());
      await prefs.setString('current_donor_blood_group', bloodGroup.label);

      await SupabaseService().updateDonorLocationPreferences(
        donorId: donorId,
        city: chosenCity,
        area: chosenArea,
        travelRadiusKm: travelLimitKm.toDouble(),
        isAway: !healthClear,
      );
      return donorId;
    } catch (e) {
      debugPrint('Error registering donor in service: $e');
      return null;
    }
  }
}
