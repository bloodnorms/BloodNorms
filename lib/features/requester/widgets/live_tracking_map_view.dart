// ============================================================================
// BloodNorms | live_tracking_map_view.dart
// Interactive Map matching pure reference with Hospital beacon & donor pins
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../shared/models/blood_bank_model.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class LiveTrackingMapView extends StatelessWidget {
  final MapController mapController;
  final LatLng centerPoint;
  final double currentRingKm;
  final List<DonorCardModel> donors;
  final List<BloodBankModel> nearbyBanks;
  final ValueChanged<DonorCardModel> onCallDonor;
  final ValueChanged<BloodBankModel>? onTapBank;
  final int needUnits;

  const LiveTrackingMapView({
    super.key,
    required this.mapController,
    required this.centerPoint,
    required this.currentRingKm,
    required this.donors,
    this.nearbyBanks = const [],
    required this.onCallDonor,
    this.onTapBank,
    this.needUnits = 2,
  });

  @override
  Widget build(BuildContext context) {
    final agreed = donors.where((d) => d.isAccepted).toList();
    final waiting = donors.where((d) => !d.isAccepted && !d.isDeclined).toList();

    return SizedBox(
      height: 260,
      width: double.infinity,
      child: Stack(
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: centerPoint,
              initialZoom: 13.2,
            ),
            children: [
              TileLayer(
                urlTemplate: LocationService.osmTileUrl,
                userAgentPackageName: 'com.arkiolabs.bloodnorms',
              ),
              MarkerLayer(
                markers: [
                  // Center Hospital / Requester Red Beacon with concentric halo
                  Marker(
                    point: centerPoint,
                    width: 34,
                    height: 34,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withOpacity(0.18),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.0),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.12),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Real Nearby Blood Bank Markers (OpenStreetMap / Partner)
                  ...nearbyBanks
                      .where((b) => b.latitude != null && b.longitude != null)
                      .map((b) {
                    return Marker(
                      point: LatLng(b.lat, b.lng),
                      width: 34,
                      height: 34,
                      child: GestureDetector(
                        onTap: () => onTapBank?.call(b),
                        child: Tooltip(
                          message: '${b.name} (${b.distanceKm.toStringAsFixed(1)} km)',
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: BrandColors.statusError, width: 1.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.14),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.local_hospital_rounded,
                                size: 17,
                                color: BrandColors.statusError,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  // Donor markers (bright/clear once accepted; faded person pins while waiting)
                  ...donors
                      .where((d) =>
                          !d.isDeclined &&
                          d.latitude != null &&
                          d.longitude != null)
                      .map((d) {
                    final isAcc = d.isAccepted;
                    final distLabel = d.distanceBand.replaceAll('< ', '').replaceAll(' away', '').trim();
                    final markerPin = Container(
                      decoration: BoxDecoration(
                        color: isAcc
                            ? const Color(0xFF10B981)
                            : const Color(0xFF6B7280),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isAcc ? Colors.white : const Color(0xFFE5E7EB),
                          width: isAcc ? 2.5 : 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(isAcc ? 0.20 : 0.10),
                            blurRadius: isAcc ? 6 : 3,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.person_rounded,
                        size: isAcc ? 18 : 15,
                        color: Colors.white,
                      ),
                    );
                    return Marker(
                      point: LatLng(d.lat, d.lng),
                      width: isAcc ? 32 : 26,
                      height: isAcc ? 32 : 26,
                      child: GestureDetector(
                        onTap: () => onCallDonor(d),
                        child: Tooltip(
                          message: isAcc
                              ? '${d.firstName} (${d.bloodGroup}) · $distLabel — Confirmed'
                              : '${d.firstName} (${d.bloodGroup}) · $distLabel — Waiting to accept',
                          child: isAcc
                              ? markerPin
                              : Opacity(opacity: 0.45, child: markerPin),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ],
          ),
          // Floating Pill Callout
          if (agreed.isNotEmpty || waiting.isNotEmpty)
            Positioned(
              top: 14,
              left: 20,
              right: 20,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    agreed.isNotEmpty
                        ? (agreed.length == 1
                            ? '${agreed.first.firstName} accepted your request'
                            : '${agreed.length} of $needUnits accepted')
                        : '${waiting.length} matching ${waiting.length == 1 ? 'donor' : 'donors'} nearby · awaiting response',
                    style: const TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                ),
              ),
            ),
          // OpenStreetMap attribution pill
          Positioned(
            bottom: 8,
            left: 10,
            child: Row(
              children: [
                Icon(Icons.public_rounded, size: 13, color: Colors.black.withOpacity(0.45)),
                const SizedBox(width: 4),
                Text(
                  '© OpenStreetMap',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.black.withOpacity(0.45),
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
          // Info circle button styling
          Positioned(
            bottom: 8,
            right: 10,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Text(
                  'i',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
