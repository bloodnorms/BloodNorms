// ============================================================================
// BloodNorms | live_tracking_controller.dart
// Realtime PostGIS/Supabase stream controller for live donor search tracking
// ============================================================================

import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/services/supabase_service.dart';

class LiveTrackingData {
  final double currentRingKm;
  final int contacted;
  final int accepted;
  final int need;
  final String hospitalName;
  final String bloodGroup;
  final double hospitalLat;
  final double hospitalLng;
  final bool isClosed;
  final String closedStatus;
  final String closedOutcome;
  final List<DonorCardModel> donors;
  final bool isLoading;

  LiveTrackingData({
    this.currentRingKm = 1.0,
    this.contacted = 0,
    this.accepted = 0,
    this.need = 1,
    this.hospitalName = 'Hospital',
    this.bloodGroup = 'Blood',
    this.hospitalLat = AppConstants.defaultLat,
    this.hospitalLng = AppConstants.defaultLng,
    this.isClosed = false,
    this.closedStatus = '',
    this.closedOutcome = '',
    this.donors = const [],
    this.isLoading = true,
  });

  LiveTrackingData copyWith({
    double? currentRingKm,
    int? contacted,
    int? accepted,
    int? need,
    String? hospitalName,
    String? bloodGroup,
    double? hospitalLat,
    double? hospitalLng,
    bool? isClosed,
    String? closedStatus,
    String? closedOutcome,
    List<DonorCardModel>? donors,
    bool? isLoading,
  }) {
    return LiveTrackingData(
      currentRingKm: currentRingKm ?? this.currentRingKm,
      contacted: contacted ?? this.contacted,
      accepted: accepted ?? this.accepted,
      need: need ?? this.need,
      hospitalName: hospitalName ?? this.hospitalName,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      hospitalLat: hospitalLat ?? this.hospitalLat,
      hospitalLng: hospitalLng ?? this.hospitalLng,
      isClosed: isClosed ?? this.isClosed,
      closedStatus: closedStatus ?? this.closedStatus,
      closedOutcome: closedOutcome ?? this.closedOutcome,
      donors: donors ?? this.donors,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class LiveTrackingController {
  final String requestId;
  final ValueChanged<LiveTrackingData> onDataChanged;
  LiveTrackingData data;

  String? _requesterPhone;
  bool _allowCompatible = true;
  bool _disposed = false;
  StreamSubscription? _requestSub;
  StreamSubscription? _contactsSub;

  LiveTrackingController({
    required this.requestId,
    required this.onDataChanged,
    required this.data,
    String? initialRequesterPhone,
  }) : _requesterPhone = initialRequesterPhone;

  void _emitData() {
    if (!_disposed) {
      onDataChanged(data);
    }
  }

  bool _isValidHospitalCoords(double lat, double lng) {
    if (lat == 0.0 || lng == 0.0) return false;
    return (lat - AppConstants.defaultLat).abs() > 0.05 ||
        (lng - AppConstants.defaultLng).abs() > 0.05;
  }

  Future<List<DonorCardModel>> _loadCombinedDonors() async {
    final hasCoords = _isValidHospitalCoords(data.hospitalLat, data.hospitalLng);
    final results = await Future.wait([
      SupabaseService().getRequestContacts(
        requestId,
        excludePhone: _requesterPhone,
        hospitalLat: hasCoords ? data.hospitalLat : null,
        hospitalLng: hasCoords ? data.hospitalLng : null,
      ),
      if (hasCoords)
        SupabaseService().findNearbyDonors(
          lat: data.hospitalLat,
          lng: data.hospitalLng,
          bloodGroup: data.bloodGroup,
          allowCompatible: _allowCompatible,
          radiusKm: max(data.currentRingKm, 30.0),
          excludePhone: _requesterPhone,
          redactPhone: true,
        )
      else
        Future.value(<DonorCardModel>[]),
    ]);

    final contacts = results[0];
    final nearby = results[1];

    final seenKeys = <String>{};
    final declinedKeys = <String>{};
    final merged = <DonorCardModel>[];

    for (final c in contacts) {
      final key = (c.donorId?.isNotEmpty == true) ? c.donorId! : c.id;
      if (c.isDeclined) {
        if (key.isNotEmpty) declinedKeys.add(key);
        continue;
      }
      if (key.isNotEmpty) seenKeys.add(key);
      merged.add(c);
    }

    for (final n in nearby) {
      final key = (n.donorId?.isNotEmpty == true) ? n.donorId! : n.id;
      if (key.isNotEmpty &&
          (seenKeys.contains(key) || declinedKeys.contains(key))) {
        continue;
      }
      if (key.isNotEmpty) seenKeys.add(key);
      merged.add(n);
    }

    // Confirmed donors first, then nearby awaiting donors by shortest ETA/distance
    merged.sort((a, b) {
      if (a.isAccepted != b.isAccepted) return a.isAccepted ? -1 : 1;
      return a.etaMinutes.compareTo(b.etaMinutes);
    });
    return merged;
  }

  Future<void> refreshWithResolvedLocation(double lat, double lng) async {
    if (_disposed || !_isValidHospitalCoords(lat, lng)) return;
    data = data.copyWith(hospitalLat: lat, hospitalLng: lng);
    _emitData();
    final merged = await _loadCombinedDonors();
    if (_disposed) return;
    data = data.copyWith(donors: merged);
    _emitData();
  }

  Future<void> start() async {
    try {
      final req = await SupabaseService().getRequest(requestId);
      if (_disposed) return;
      if (req != null) {
        _requesterPhone = req['requester_phone']?.toString() ?? _requesterPhone;
        _allowCompatible = req['allow_compatible'] != false;
        final status = req['status']?.toString();
        final lat = (req['hospital_lat'] as num?)?.toDouble();
        final lng = (req['hospital_lng'] as num?)?.toDouble();

        data = data.copyWith(
          isClosed: status == 'cancelled' || status == 'fulfilled',
          closedStatus: status ?? '',
          closedOutcome: req['outcome']?.toString() ?? '',
          currentRingKm: (req['current_ring_km'] as num?)?.toDouble() ?? data.currentRingKm,
          contacted: (req['donors_contacted'] as num?)?.toInt() ?? data.contacted,
          accepted: (req['donors_accepted'] as num?)?.toInt() ?? data.accepted,
          need: (req['units_needed'] as num?)?.toInt() ?? data.need,
          bloodGroup: req['blood_group']?.toString() ?? data.bloodGroup,
          hospitalName: req['hospital_name']?.toString() ?? data.hospitalName,
          hospitalLat: (lat != null && lat != 0.0) ? lat : data.hospitalLat,
          hospitalLng: (lng != null && lng != 0.0) ? lng : data.hospitalLng,
        );
        _emitData();
      }

      final combinedDonors = await _loadCombinedDonors();
      if (_disposed) return;
      final acceptedCount = combinedDonors.where((d) => d.isAccepted).length;
      final contactedCount = (req?['donors_contacted'] as num?)?.toInt();
      final reqAcceptedCount = (req?['donors_accepted'] as num?)?.toInt();
      data = data.copyWith(
        donors: combinedDonors,
        contacted: contactedCount ?? combinedDonors.length,
        accepted: reqAcceptedCount ?? acceptedCount,
        isLoading: false,
      );
      _emitData();
    } catch (e) {
      debugPrint('Error starting live tracking: $e');
      if (_disposed) return;
      data = data.copyWith(isLoading: false);
      _emitData();
    }

    if (_disposed) return;
    _requestSub = SupabaseService().streamRequest(requestId).listen(
      (row) async {
        if (_disposed || row == null) return;
        _requesterPhone = row['requester_phone']?.toString() ?? _requesterPhone;
        _allowCompatible = row['allow_compatible'] != false;
        final status = row['status']?.toString();
        final lat = (row['hospital_lat'] as num?)?.toDouble();
        final lng = (row['hospital_lng'] as num?)?.toDouble();
        final nextRing = (row['current_ring_km'] as num?)?.toDouble() ?? data.currentRingKm;
        final ringChanged = (nextRing - data.currentRingKm).abs() > 0.1;

        data = data.copyWith(
          isClosed: status == 'cancelled' || status == 'fulfilled',
          closedStatus: status ?? '',
          closedOutcome: row['outcome']?.toString() ?? '',
          currentRingKm: nextRing,
          contacted: (row['donors_contacted'] as num?)?.toInt() ?? data.contacted,
          accepted: (row['donors_accepted'] as num?)?.toInt() ?? data.accepted,
          need: (row['units_needed'] as num?)?.toInt() ?? data.need,
          bloodGroup: row['blood_group']?.toString() ?? data.bloodGroup,
          hospitalName: row['hospital_name']?.toString() ?? data.hospitalName,
          hospitalLat: (lat != null && lat != 0.0) ? lat : data.hospitalLat,
          hospitalLng: (lng != null && lng != 0.0) ? lng : data.hospitalLng,
        );
        _emitData();

        if (ringChanged) {
          final refreshed = await _loadCombinedDonors();
          if (_disposed) return;
          data = data.copyWith(donors: refreshed);
          _emitData();
        }
      },
      onError: (e) => debugPrint('Live request stream error: $e'),
    );

    _contactsSub = SupabaseService().streamRequestContacts(requestId).listen(
      (rows) async {
        if (_disposed) return;
        final updated = await _loadCombinedDonors();
        if (_disposed) return;
        final acceptedCount = updated.where((d) => d.isAccepted).length;
        data = data.copyWith(
          donors: updated,
          contacted: updated.isNotEmpty ? updated.length : data.contacted,
          accepted: acceptedCount,
        );
        _emitData();
      },
      onError: (e) => debugPrint('Live contacts stream error: $e'),
    );
  }

  void dispose() {
    _disposed = true;
    _requestSub?.cancel();
    _contactsSub?.cancel();
  }
}

