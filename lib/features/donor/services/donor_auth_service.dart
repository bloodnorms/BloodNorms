// ============================================================================
// BloodNorms | lib/features/donor/services/donor_auth_service.dart
// Verified OTP session manager for Donor Portal & DPDP lifecycle cleanup
// ============================================================================

import 'package:shared_preferences/shared_preferences.dart';

class DonorAuthService {
  static const String kDonorIdKey = 'current_donor_id';
  static const String kDonorNameKey = 'current_donor_name';
  static const String kDonorPhoneKey = 'current_donor_phone';
  static const String kDonorBloodGroupKey = 'current_donor_blood_group';
  static const String kDonorVerifiedKey = 'bn_donor_verified';
  static const String kDonorEditTokenKey = 'bn_donor_edit_token';
  static const String kDonorVerifiedAtKey = 'bn_donor_verified_at';

  static final RegExp indianMobileRegex = RegExp(r'^[6-9]\d{9}$');
  static final RegExp emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );
  static const int maxSessionDays = 30;

  /// Validates canonical UUID strings before sending client mutations.
  static bool isValidUuid(String? raw) {
    final clean = raw?.trim() ?? '';
    return clean.isNotEmpty && uuidRegex.hasMatch(clean);
  }

  /// Extract 10-digit Indian mobile number or null if invalid.
  static String? extractValidIndianTail10(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) return null;
    final tail10 = digits.substring(digits.length - 10);
    return indianMobileRegex.hasMatch(tail10) ? tail10 : null;
  }

  /// Normalize to +91XXXXXXXXXX or return null if invalid.
  static String? normalizeIndianPhone(String raw) {
    final tail10 = extractValidIndianTail10(raw);
    return tail10 != null ? '+91$tail10' : null;
  }

  /// Returns true only if the donor has an active, unexpired OTP-verified session.
  static Future<bool> isAuthenticated() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(kDonorIdKey)?.trim() ?? '';
    final verified = prefs.getBool(kDonorVerifiedKey) ?? false;
    if (!verified || !isValidUuid(id)) return false;

    final verifiedAtRaw = prefs.getString(kDonorVerifiedAtKey)?.trim() ?? '';
    if (verifiedAtRaw.isNotEmpty) {
      final verifiedAt = DateTime.tryParse(verifiedAtRaw);
      if (verifiedAt != null &&
          DateTime.now().difference(verifiedAt).inDays > maxSessionDays) {
        await clearSession(donorId: id);
        return false;
      }
    }
    return true;
  }

  static Future<String?> getEditToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(kDonorEditTokenKey)?.trim() ?? '';
    return token.isEmpty ? null : token;
  }

  /// Persist verified donor session details from OTP verification or registration.
  static Future<void> saveVerifiedSession({
    required String donorId,
    required String fullName,
    required String phone,
    required String bloodGroup,
    String? editToken,
    String? city,
    String? area,
    double? travelRadiusKm,
    bool? isAway,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kDonorIdKey, donorId);
    await prefs.setString(kDonorNameKey, fullName);
    await prefs.setString(kDonorPhoneKey, phone);
    await prefs.setString(kDonorBloodGroupKey, bloodGroup);
    await prefs.setBool(kDonorVerifiedKey, true);
    await prefs.setString(
      kDonorVerifiedAtKey,
      DateTime.now().toIso8601String(),
    );
    if (editToken != null && editToken.isNotEmpty) {
      await prefs.setString(kDonorEditTokenKey, editToken);
    }
    if (city != null && city.isNotEmpty) {
      await prefs.setString('donor_city_$donorId', city);
    }
    if (area != null && area.isNotEmpty) {
      await prefs.setString('donor_area_$donorId', area);
    }
    if (travelRadiusKm != null) {
      await prefs.setDouble('donor_travel_radius_$donorId', travelRadiusKm);
    }
    if (isAway != null) {
      await prefs.setBool('donor_is_away_$donorId', isAway);
    }
  }

  /// Clear all donor session and cached preference keys on sign-out or account deletion.
  static Future<void> clearSession({String? donorId}) async {
    final prefs = await SharedPreferences.getInstance();
    final id = donorId ?? prefs.getString(kDonorIdKey);
    await prefs.remove(kDonorIdKey);
    await prefs.remove(kDonorNameKey);
    await prefs.remove(kDonorPhoneKey);
    await prefs.remove(kDonorBloodGroupKey);
    await prefs.remove(kDonorVerifiedKey);
    await prefs.remove(kDonorEditTokenKey);
    await prefs.remove(kDonorVerifiedAtKey);

    if (id != null && id.isNotEmpty) {
      await prefs.remove('donor_city_$id');
      await prefs.remove('donor_area_$id');
      await prefs.remove('donor_travel_radius_$id');
      await prefs.remove('donor_is_away_$id');
      await prefs.remove('donor_away_reason_$id');
      await prefs.remove('donor_badges_$id');
      await prefs.remove('donor_declined_requests_$id');
    }
  }
}
