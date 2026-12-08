// ============================================================================
// BloodNorms | geo_utils.dart
// Geospatial distance calculations using Haversine formula
// ============================================================================

import 'dart:math';

/// Calculate distance between two coordinates in kilometers using Haversine formula
double calculateHaversineDistanceKm(
  double lat1,
  double lon1,
  double lat2,
  double lon2,
) {
  const p = 0.017453292519943295; // Math.PI / 180
  final rawA = 0.5 -
      cos((lat2 - lat1) * p) / 2 +
      cos(lat1 * p) *
          cos(lat2 * p) *
          (1 - cos((lon2 - lon1) * p)) /
          2;
  final a = rawA.clamp(0.0, 1.0);
  return 12742 * asin(sqrt(a)); // 2 * R; R = 6371 km
}

