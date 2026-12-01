// ============================================================================
// BloodNorms | shared/models/blood_bank_model.dart
//
// Data model for BloodNorms partner blood banks (from Supabase) AND live
// public blood banks discovered via OpenStreetMap for any city in India.
// ============================================================================

class BloodBankModel {
  final String id;
  final String name;
  final String address;
  final String city;
  final String? district;
  final List<String> phones;
  final bool is24x7;
  final double distanceKm;
  final int stockUnits;
  final String stockFreshness;
  final int trustScore;
  final String trustLabel;
  final DateTime? stockUpdatedAt;
  final double? latitude;
  final double? longitude;
  final bool isPartnerVerified;

  double get lat => latitude ?? 0.0;
  double get lng => longitude ?? 0.0;
  double get distanceMeters => distanceKm * 1000;
  int get unitsAvailable => stockUnits;
  bool get isOpen24x7 => is24x7;

  /// Primary listed phone number, or empty string if unprovided in directory.
  String get phone => phones.isNotEmpty ? phones.first : '';

  const BloodBankModel({
    required this.id,
    required this.name,
    required this.address,
    required this.city,
    this.district,
    required this.phones,
    required this.is24x7,
    required this.distanceKm,
    required this.stockUnits,
    required this.stockFreshness,
    required this.trustScore,
    required this.trustLabel,
    this.stockUpdatedAt,
    this.latitude,
    this.longitude,
    this.isPartnerVerified = true,
  });

  factory BloodBankModel.fromJson(Map<String, dynamic> json) {
    final rawPhones = json['phones'];
    List<String> parsedPhones = [];
    if (rawPhones is List) {
      parsedPhones = rawPhones.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    } else if (rawPhones is String && rawPhones.isNotEmpty) {
      parsedPhones = [rawPhones];
    }

    final partnerVerified = json['is_partner_verified'] != false;

    final rawTrust = json['trust_score'];
    int parsedTrust = partnerVerified ? 80 : 0;
    if (rawTrust is num) {
      parsedTrust = rawTrust.toInt();
    } else if (rawTrust is String) {
      parsedTrust = double.tryParse(rawTrust)?.toInt() ?? (partnerVerified ? 80 : 0);
    }

    final units = ((json['units_available'] ?? json['stock_units'] ?? json['units']) as num?)?.toInt() ?? 0;

    return BloodBankModel(
      id: (json['bank_id'] ?? json['id'])?.toString() ?? '',
      name: (json['bank_name'] ?? json['name'])?.toString() ?? 'Blood Bank',
      address: json['address']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      district: json['district']?.toString(),
      phones: parsedPhones,
      is24x7: json['is_24x7'] == true,
      distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0.0,
      stockUnits: units,
      stockFreshness: json['stock_freshness']?.toString() ??
          (partnerVerified ? (units > 0 ? 'verified' : 'fresh') : 'unknown'),
      trustScore: parsedTrust,
      trustLabel: !partnerVerified
          ? 'OSM Directory'
          : (parsedTrust >= 85 ? 'Reliable' : (parsedTrust >= 70 ? 'OK' : 'Unverified')),
      stockUpdatedAt: (json['stock_updated_at'] ?? json['updated_at']) != null
          ? DateTime.tryParse((json['stock_updated_at'] ?? json['updated_at']).toString())
          : null,
      latitude: (json['lat'] ?? json['latitude']) != null
          ? ((json['lat'] ?? json['latitude']) as num).toDouble()
          : null,
      longitude: (json['lng'] ?? json['longitude']) != null
          ? ((json['lng'] ?? json['longitude']) as num).toDouble()
          : null,
      isPartnerVerified: partnerVerified,
    );
  }
}
