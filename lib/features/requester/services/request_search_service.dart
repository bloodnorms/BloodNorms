// ============================================================================
// BloodNorms | request_search_service.dart
// Donor discovery and contact list queries for emergency requests
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/constants/blood_groups.dart';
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

  /// Find nearby eligible donors via live geo query (with RPC fallback)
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
    if (client != null) {
      if (redactPhone) {
        try {
          final maskedRes = await client.rpc('find_nearby_donors_masked', params: {
            'p_lat': lat,
            'p_lng': lng,
            'p_blood_group': bloodGroup,
            'p_allow_compatible': allowCompatible,
            'p_radius_km': radiusKm,
            'p_exclude_phone': excludePhone,
          });
          if (maskedRes is List) {
            return maskedRes.map((item) {
              final m = Map<String, dynamic>.from(item);
              final distKm = (m['distance_km'] as num?)?.toDouble() ?? 0.0;
              final dId = m['donor_id']?.toString() ?? '';
              return DonorCardModel(
                id: dId,
                donorId: dId,
                firstName: m['first_name']?.toString() ?? 'Donor',
                bloodGroup: m['blood_group']?.toString() ?? bloodGroup,
                distanceBand: '${distKm.toStringAsFixed(1)} km',
                etaMinutes: (distKm * 3.5).round().clamp(5, 90),
                status: 'queued',
                isStandby: false,
                phoneRevealed: false,
                phone: null,
                latitude: (m['home_lat'] as num?)?.toDouble(),
                longitude: (m['home_lng'] as num?)?.toDouble(),
              );
            }).toList();
          }
        } catch (e) {
          debugPrint('find_nearby_donors_masked RPC fallback: $e');
        }
      }

      try {
        final res = await client
            .from('donors')
            .select(
                'id, first_name, full_name, blood_group, phone, whatsapp_number, gender, dob, state, is_away, health_clear, donor_location(home_lat, home_lng)')
            .eq('state', 'active')
            .limit(100);

        if (res.isNotEmpty) {
          final reqBg = BloodGroup.fromString(bloodGroup);
          final matched = <({double distKm, DonorCardModel card})>[];

          for (final d in res) {
            if (d['is_away'] == true || d['health_clear'] == false) continue;

            final dPhone = d['phone']?.toString();
            final dWa = d['whatsapp_number']?.toString();
            if (excludePhone != null &&
                excludePhone.isNotEmpty &&
                (PhoneUtils.isSamePhone(dPhone, excludePhone) ||
                    PhoneUtils.isSamePhone(dWa, excludePhone))) {
              continue;
            }

            final (dLat, dLng) = _extractHomeCoords(d['donor_location']);
            if (dLat == null || dLng == null) continue;

            final donorBgStr = d['blood_group']?.toString() ?? '';
            final donorBg = BloodGroup.fromString(donorBgStr);
            if (reqBg != null && donorBg != null) {
              final ok =
                  allowCompatible ? donorBg.canDonateTo(reqBg) : donorBg == reqBg;
              if (!ok) continue;
            }

            final distKm = calculateHaversineDistanceKm(lat, lng, dLat, dLng);
            if (distKm > radiusKm) continue;

            final id = d['id']?.toString() ?? '';
            final displayName =
                d['full_name']?.toString().trim().isNotEmpty == true
                    ? d['full_name'].toString().trim()
                    : (d['first_name']?.toString() ?? 'Donor');

            matched.add((
              distKm: distKm,
              card: DonorCardModel(
                id: id,
                donorId: id,
                firstName: displayName,
                bloodGroup: donorBgStr.isNotEmpty ? donorBgStr : bloodGroup,
                distanceBand: '${distKm.toStringAsFixed(1)} km',
                etaMinutes: (distKm * 3.5).round().clamp(5, 90),
                status: 'queued',
                isStandby: false,
                phoneRevealed: !redactPhone,
                phone: redactPhone ? null : dPhone,
                latitude: dLat,
                longitude: dLng,
                gender: d['gender']?.toString(),
                age: _ageFromDob(d['dob']),
              ),
            ));
          }

          matched.sort((a, b) => a.distKm.compareTo(b.distKm));
          return matched.map((m) => m.card).toList();
        }
      } catch (e) {
        debugPrint('direct donors query error: $e');
      }

      try {
        final res = await client.rpc('find_nearby_eligible_donors', params: {
          'p_hospital_lat': lat,
          'p_hospital_lng': lng,
          'p_blood_group': bloodGroup,
          'p_allow_compatible': allowCompatible,
          'p_radius_km': radiusKm,
        });

        if (res is List && res.isNotEmpty) {
          return res.map((item) {
            final map = Map<String, dynamic>.from(item);
            if (redactPhone) {
              map.remove('phone');
              map['phone_revealed'] = false;
            }
            return DonorCardModel.fromJson(map);
          }).toList();
        }
      } catch (e) {
        debugPrint('find_nearby_eligible_donors RPC error: $e');
      }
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
                'id, request_id, donor_id, ring_km, distance_km, status, donation_code, donors (id, first_name, full_name, blood_group, phone, whatsapp_number, gender, dob, donor_location (home_lat, home_lng))')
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
                  hospitalLat, hospitalLng, dLat, dLng);
            }
            distKm ??= (row['ring_km'] as num?)?.toDouble() ?? 1.5;

            final rawStatus = row['status']?.toString() ?? 'queued';
            final isAccepted =
                const ['accepted', 'on_the_way', 'arrived', 'donated']
                    .contains(rawStatus);

            result.add(DonorCardModel(
              id: row['id']?.toString() ?? '',
              donorId: (row['donor_id'] ?? donor['id'])?.toString(),
              firstName: donor['full_name']?.toString() ??
                  donor['first_name']?.toString() ??
                  'Donor',
              bloodGroup: donor['blood_group']?.toString() ?? 'O+',
              distanceBand: '${distKm.toStringAsFixed(1)} km',
              etaMinutes: (distKm * 8).toInt().clamp(10, 45),
              status: rawStatus,
              isStandby: rawStatus == 'standby',
              phoneRevealed: isAccepted,
              phone: isAccepted ? dPhone : null,
              donationCode:
                  isAccepted ? row['donation_code']?.toString() : null,
              latitude: dLat,
              longitude: dLng,
              gender: donor['gender']?.toString() ?? 'Male',
              age: _ageFromDob(donor['dob']) ?? 23,
            ));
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
