// ============================================================================
// BloodNorms | request_search_service.dart
// Donor discovery and contact list queries for emergency requests
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/models/donor_card_model.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/utils/geo_utils.dart';
import '../../../shared/utils/phone_utils.dart';

class RequestSearchService {
  static final RequestSearchService _instance =
      RequestSearchService._internal();
  factory RequestSearchService() => _instance;
  RequestSearchService._internal();

  SupabaseClient? get _client => SupabaseService().client;

  int? _ageFromDob(dynamic dobValue) {
    final dobStr = dobValue?.toString();
    if (dobStr == null || dobStr.isEmpty) return null;
    final birthYear = DateTime.tryParse(dobStr)?.year;
    if (birthYear == null) return null;
    return DateTime.now().year - birthYear;
  }

  (double?, double?) _extractHomeCoords(dynamic locs) {
    if (locs is List && locs.isNotEmpty) {
      return (
        (locs.first['home_lat'] as num?)?.toDouble(),
        (locs.first['home_lng'] as num?)?.toDouble(),
      );
    }
    if (locs is Map) {
      return (
        (locs['home_lat'] as num?)?.toDouble(),
        (locs['home_lng'] as num?)?.toDouble(),
      );
    }
    return (null, null);
  }

  /// Find nearby eligible donors via masked RPC discovery (fail-closed when redactPhone == true)
  Future<List<DonorCardModel>> findNearbyDonors({
    required double lat,
    required double lng,
    required String bloodGroup,
    bool allowCompatible = true,
    double radiusKm = 30.0,
    String? excludePhone,
    bool redactPhone = true,
  }) async {
    final client = _client;
    if (client == null) return const [];

    if (redactPhone) {
      try {
        final maskedRes = await client.rpc(
          'find_nearby_donors_masked',
          params: {
            'p_lat': lat,
            'p_lng': lng,
            'p_blood_group': bloodGroup,
            'p_allow_compatible': allowCompatible,
            'p_radius_km': radiusKm,
            'p_exclude_phone': excludePhone,
          },
        );
        if (maskedRes is List) {
          final result = <({double distKm, DonorCardModel card})>[];
          for (final item in maskedRes) {
            final m = Map<String, dynamic>.from(item as Map);
            final distKm = (m['distance_km'] as num?)?.toDouble();
            final homeLat = (m['home_lat'] as num?)?.toDouble();
            final homeLng = (m['home_lng'] as num?)?.toDouble();
            final effectiveDist =
                distKm ??
                ((homeLat != null && homeLng != null)
                    ? calculateHaversineDistanceKm(lat, lng, homeLat, homeLng)
                    : null);
            if (effectiveDist != null && effectiveDist > radiusKm) continue;
            final maxTravel = (m['travel_radius_km'] as num?)?.toDouble();
            if (maxTravel != null &&
                effectiveDist != null &&
                effectiveDist > maxTravel) {
              continue;
            }
            final dId = m['donor_id']?.toString() ?? '';
            result.add((
              distKm: effectiveDist ?? 0.0,
              card: DonorCardModel(
                id: dId,
                donorId: dId,
                firstName: m['first_name']?.toString() ?? 'Verified Donor',
                bloodGroup: m['blood_group']?.toString() ?? bloodGroup,
                distanceBand: effectiveDist != null
                    ? '${effectiveDist.toStringAsFixed(1)} km'
                    : '',
                etaMinutes: effectiveDist != null
                    ? (effectiveDist * 3.5).round().clamp(5, 90)
                    : 15,
                status: 'queued',
                isStandby: false,
                phoneRevealed: false,
                phone: null,
                latitude: homeLat,
                longitude: homeLng,
              ),
            ));
          }
          result.sort((a, b) => a.distKm.compareTo(b.distKm));
          return result.map((e) => e.card).toList();
        }
      } catch (e) {
        debugPrint('find_nearby_donors_masked RPC error: $e');
      }
      // Security: Never fall back to querying raw `donors` table PII when phone must be redacted
      return const [];
    }

    try {
      final res = await client.rpc(
        'find_nearby_eligible_donors',
        params: {
          'p_hospital_lat': lat,
          'p_hospital_lng': lng,
          'p_blood_group': bloodGroup,
          'p_allow_compatible': allowCompatible,
          'p_radius_km': radiusKm,
        },
      );

      if (res is List && res.isNotEmpty) {
        return res.map((item) {
          final map = Map<String, dynamic>.from(item as Map);
          return DonorCardModel.fromJson(map);
        }).toList();
      }
    } catch (e) {
      debugPrint('find_nearby_eligible_donors RPC error: $e');
    }
    return const [];
  }

  /// Get contacts for an active request
  Future<List<DonorCardModel>> getRequestContacts(
    String requestId, {
    String? excludePhone,
    double? hospitalLat,
    double? hospitalLng,
  }) async {
    final client = _client;
    if (client != null) {
      try {
        final res = await client
            .from('request_contacts')
            .select(
              'id, request_id, donor_id, ring_km, distance_km, status, donation_code, donors (id, first_name, full_name, blood_group, phone, whatsapp_number, gender, dob, donor_location (home_lat, home_lng))',
            )
            .eq('request_id', requestId);

        if (res.isNotEmpty) {
          final result = <DonorCardModel>[];
          for (final row in res) {
            final donor = row['donors'] as Map<String, dynamic>? ?? {};
            final dPhone = donor['phone']?.toString();
            final dWa = donor['whatsapp_number']?.toString();
            if (excludePhone != null &&
                excludePhone.isNotEmpty &&
                (PhoneUtils.isSamePhone(dPhone, excludePhone) ||
                    PhoneUtils.isSamePhone(dWa, excludePhone))) {
              continue;
            }

            final (dLat, dLng) = _extractHomeCoords(donor['donor_location']);

            double? distKm = (row['distance_km'] as num?)?.toDouble();
            if (distKm == null &&
                hospitalLat != null &&
                hospitalLng != null &&
                dLat != null &&
                dLng != null) {
              distKm = calculateHaversineDistanceKm(
                hospitalLat,
                hospitalLng,
                dLat,
                dLng,
              );
            }
            distKm ??= (row['ring_km'] as num?)?.toDouble();

            final rawStatus = row['status']?.toString() ?? 'queued';
            final isAccepted = const [
              'accepted',
              'on_the_way',
              'arrived',
              'donated',
            ].contains(rawStatus);

            final donorBg = donor['blood_group']?.toString() ?? '';
            final rawGender = donor['gender']?.toString();

            result.add(
              DonorCardModel(
                id: row['id']?.toString() ?? '',
                donorId: (row['donor_id'] ?? donor['id'])?.toString(),
                firstName:
                    donor['full_name']?.toString() ??
                    donor['first_name']?.toString() ??
                    'Donor',
                bloodGroup: donorBg.isNotEmpty ? donorBg : 'Unknown',
                distanceBand: distKm != null
                    ? '${distKm.toStringAsFixed(1)} km'
                    : '',
                etaMinutes: distKm != null
                    ? (distKm * 8).toInt().clamp(10, 45)
                    : 15,
                status: rawStatus,
                isStandby: rawStatus == 'standby',
                phoneRevealed: isAccepted,
                phone: isAccepted ? dPhone : null,
                donationCode: isAccepted
                    ? row['donation_code']?.toString()
                    : null,
                latitude: dLat,
                longitude: dLng,
                gender: (rawGender != null && rawGender.isNotEmpty)
                    ? rawGender
                    : null,
                age: _ageFromDob(donor['dob']),
              ),
            );
          }
          return result;
        }
      } catch (e) {
        debugPrint('getRequestContacts error: $e');
      }
    }
    return const [];
  }
}
