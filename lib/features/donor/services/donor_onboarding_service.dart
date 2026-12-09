// ============================================================================
// BloodNorms | donor_onboarding_service.dart
// Registration and real geocoded location persistence for donor onboarding flow
// ============================================================================

import 'package:flutter/foundation.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import 'donor_auth_service.dart';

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
    final normalizedPhone = DonorAuthService.normalizeIndianPhone(phone);
    if (normalizedPhone == null) return null;

    final chosenCity = city.trim();
    if (chosenCity.isEmpty) return null;
    final chosenArea = area.trim().isEmpty ? chosenCity : area.trim();
    final safeAge = age.clamp(18, 65);

    double? dLat = lat;
    double? dLng = lng;

    // Never persist national centroid coordinates into donor_location (AGENTS.md Invariant #5)
    final isCentroid =
        dLat != null &&
        dLng != null &&
        (dLat - AppConstants.defaultLat).abs() < 0.01 &&
        (dLng - AppConstants.defaultLng).abs() < 0.01;
    if (dLat == null || dLng == null || isCentroid) {
      dLat = null;
      dLng = null;
      try {
        final query = chosenArea == chosenCity
            ? chosenCity
            : '$chosenArea, $chosenCity';
        final places = await LocationService.searchPlace(query);
        if (places.isNotEmpty) {
          dLat = places.first.lat;
          dLng = places.first.lng;
        }
      } catch (_) {}
    }

    if (dLat == null || dLng == null) {
      debugPrint(
        'DonorOnboardingService: Unable to geocode $chosenArea, $chosenCity',
      );
      return null;
    }

    try {
      final donorId = await SupabaseService().registerDonor(
        fullName: fullName.trim(),
        phone: normalizedPhone,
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

      await DonorAuthService.saveVerifiedSession(
        donorId: donorId,
        fullName: fullName.trim(),
        phone: normalizedPhone,
        bloodGroup: bloodGroup.label,
        city: chosenCity,
        area: chosenArea,
        travelRadiusKm: travelLimitKm.toDouble(),
        isAway: !healthClear,
      );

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
