// ============================================================================
// BloodNorms | broadcast_audience_filter.dart
// Geo-targeted broadcast audience calculation over live Supabase donor records
// ============================================================================

import '../../../shared/utils/geo_utils.dart';

/// Computes eligible and suppressed donor lists from live Supabase donor rows.
Map<String, dynamic> computeAudienceFromDonors({
  required List<Map<String, dynamic>> donors,
  required double? effectiveLat,
  required double? effectiveLng,
  required String targetCity,
  required double radiusKm,
  required bool respectTravelCap,
  required String bloodGroup,
  required String channel,
  String? campId,
  String venueName = 'Designated Center',
}) {
  final eligible = <Map<String, dynamic>>[];
  final suppressedDonors = <Map<String, dynamic>>[];
  final areaBreakdown = <String, int>{};
  final suppressionSummary = <String, int>{};

  for (final d in donors) {
    if ((d['state']?.toString().toLowerCase() ?? 'active') != 'active') {
      suppressionSummary['inactive_state'] =
          (suppressionSummary['inactive_state'] ?? 0) + 1;
      continue;
    }

    final dCity = d['city']?.toString() ?? '';
    final dArea =
        d['area']?.toString() ??
        (dCity.isNotEmpty ? dCity : 'Unspecified Area');
    final dLat = (d['lat'] as num?)?.toDouble();
    final dLng = (d['lng'] as num?)?.toDouble();
    final maxRad = (d['travel_radius_km'] as num?)?.toDouble() ?? 15.0;
    final isAway = d['is_away'] == true;

    final double? distKm =
        (effectiveLat != null &&
            effectiveLng != null &&
            dLat != null &&
            dLng != null)
        ? calculateHaversineDistanceKm(effectiveLat, effectiveLng, dLat, dLng)
        : null;

    if (isAway) {
      suppressionSummary['out_of_town'] =
          (suppressionSummary['out_of_town'] ?? 0) + 1;
      suppressedDonors.add({
        'id': d['id'],
        'name': d['full_name'],
        'blood_group': d['blood_group'],
        'city': dCity,
        'distance_km': distKm != null
            ? double.parse(distKm.toStringAsFixed(1))
            : null,
        'reason': 'Donor is currently marked Out of Station / Away',
      });
      continue;
    }

    if (bloodGroup != 'All' && d['blood_group'] != bloodGroup) {
      suppressionSummary['blood_mismatch'] =
          (suppressionSummary['blood_mismatch'] ?? 0) + 1;
      suppressedDonors.add({
        'id': d['id'],
        'name': d['full_name'],
        'blood_group': d['blood_group'],
        'city': dCity,
        'distance_km': distKm != null
            ? double.parse(distKm.toStringAsFixed(1))
            : null,
        'reason': 'Blood group mismatch (${d['blood_group']})',
      });
      continue;
    }

    if (targetCity != 'All' &&
        !dCity.toLowerCase().contains(targetCity.toLowerCase())) {
      suppressionSummary['different_city'] =
          (suppressionSummary['different_city'] ?? 0) + 1;
      suppressedDonors.add({
        'id': d['id'],
        'name': d['full_name'],
        'blood_group': d['blood_group'],
        'city': dCity,
        'distance_km': distKm != null
            ? double.parse(distKm.toStringAsFixed(1))
            : null,
        'reason': 'Different city ($dCity vs $targetCity)',
      });
      continue;
    }

    if (distKm != null && distKm > radiusKm) {
      suppressionSummary['outside_radius'] =
          (suppressionSummary['outside_radius'] ?? 0) + 1;
      suppressedDonors.add({
        'id': d['id'],
        'name': d['full_name'],
        'blood_group': d['blood_group'],
        'city': dCity,
        'distance_km': double.parse(distKm.toStringAsFixed(1)),
        'reason':
            'Outside target radius (${distKm.toStringAsFixed(1)} km > ${radiusKm.toStringAsFixed(1)} km)',
      });
      continue;
    }

    if (respectTravelCap && distKm != null && distKm > maxRad) {
      suppressionSummary['exceeds_travel_cap'] =
          (suppressionSummary['exceeds_travel_cap'] ?? 0) + 1;
      suppressedDonors.add({
        'id': d['id'],
        'name': d['full_name'],
        'blood_group': d['blood_group'],
        'city': dCity,
        'distance_km': double.parse(distKm.toStringAsFixed(1)),
        'reason':
            'Exceeds donor travel limit (${maxRad.toInt()} km < ${distKm.toStringAsFixed(1)} km)',
      });
      continue;
    }

    areaBreakdown[dArea] = (areaBreakdown[dArea] ?? 0) + 1;
    eligible.add({
      'id': d['id'],
      'name': d['full_name'],
      'blood_group': d['blood_group'],
      'distance_km': distKm != null
          ? double.parse(distKm.toStringAsFixed(1))
          : 0.0,
      'city': dCity,
      'area': dArea,
      'travel_radius_km': maxRad,
    });
  }

  final unitRate = channel == 'sms' ? 0.28 : 0.85;
  final totalCost = double.parse(
    (eligible.length * unitRate).toStringAsFixed(2),
  );

  return {
    'camp_id': campId,
    'venue_name': venueName,
    'eligible_count': eligible.length,
    'suppressed_count': suppressedDonors.length,
    'target_city': targetCity,
    'center_lat': effectiveLat,
    'center_lng': effectiveLng,
    'radius_km': radiusKm,
    'unit_rate_inr': unitRate,
    'estimated_cost_inr': totalCost,
    'requires_approval': eligible.length > 200,
    'sample_donors': eligible,
    'suppressed_donors': suppressedDonors,
    'area_breakdown': areaBreakdown,
    'suppression_summary': suppressionSummary,
  };
}
