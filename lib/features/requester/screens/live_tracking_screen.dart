// ============================================================================
// BloodNorms | live_tracking_screen.dart
// Live tracking screen matching pure reference with Map & Accepted Donors
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/models/blood_bank_model.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/screen_header.dart';
import '../controllers/live_tracking_controller.dart';
import '../providers/request_flow_provider.dart';
import '../widgets/bank_inventory_card.dart';
import '../widgets/live_tracking_contact_dialogs.dart';
import '../widgets/live_tracking_donors_section.dart';
import '../widgets/live_tracking_fulfillment_dialogs.dart';
import '../widgets/live_tracking_map_view.dart';

class LiveTrackingScreen extends StatefulWidget {
  final String requestId;

  const LiveTrackingScreen({super.key, required this.requestId});

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  late LiveTrackingController _controller;
  late LiveTrackingData _data;
  final MapController _mapController = MapController();

  List<BloodBankModel> _nearbyBanks = [];
  bool _banksLoading = false;
  bool _attemptedGeocode = false;
  double? _lastCenteredLat;
  double? _lastCenteredLng;
  double? _loadedBanksLat;
  double? _loadedBanksLng;
  String? _selectedBankId;

  bool _isCentroid(double lat, double lng) =>
      (lat - AppConstants.defaultLat).abs() < 0.001 &&
      (lng - AppConstants.defaultLng).abs() < 0.001;

  @override
  void initState() {
    super.initState();
    final f = globalRequestFlow.state;
    _data = LiveTrackingData(
      need: f.units > 0 ? f.units : 1,
      bloodGroup: f.bloodGroup?.label ?? 'O+',
      hospitalLat: f.lat,
      hospitalLng: f.lng,
      hospitalName: f.hospitalName.isNotEmpty ? f.hospitalName : f.placeLabel,
    );

    if (!_isCentroid(f.lat, f.lng)) {
      _lastCenteredLat = f.lat;
      _lastCenteredLng = f.lng;
      _loadNearbyBanks(f.lat, f.lng, _data.bloodGroup);
    }

    _controller = LiveTrackingController(
      requestId: widget.requestId,
      data: _data,
      onDataChanged: _handleDataChanged,
    )..start();
  }

  void _handleDataChanged(LiveTrackingData newData) {
    if (!mounted) return;
    setState(() => _data = newData);

    if (!_isCentroid(newData.hospitalLat, newData.hospitalLng)) {
      _syncMapAndBanksIfNeeded(
        newData.hospitalLat,
        newData.hospitalLng,
        newData.bloodGroup,
      );
    } else if (!newData.isLoading && !_attemptedGeocode) {
      _attemptedGeocode = true;
      _geocodeFallbackHospital(newData.hospitalName, newData.bloodGroup);
    }
  }

  Future<void> _geocodeFallbackHospital(String hospitalName, String bloodGroup) async {
    final clean = hospitalName.trim();
    if (clean.isEmpty ||
        clean == 'Hospital' ||
        clean == 'Select Hospital / City in India') {
      return;
    }
    final places = await LocationService.searchPlace(clean);
    if (!mounted || places.isEmpty) return;
    final first = places.first;
    await _controller.refreshWithResolvedLocation(first.lat, first.lng);
    _syncMapAndBanksIfNeeded(first.lat, first.lng, bloodGroup);
  }

  void _syncMapAndBanksIfNeeded(double lat, double lng, String bloodGroup) {
    final moved = _lastCenteredLat == null ||
        (lat - _lastCenteredLat!).abs() > 0.0005 ||
        (lng - _lastCenteredLng!).abs() > 0.0005;
    if (moved) {
      _lastCenteredLat = lat;
      _lastCenteredLng = lng;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          _mapController.move(LatLng(lat, lng), 13.2);
        } catch (_) {}
      });
    }

    final shouldReloadBanks = _loadedBanksLat == null ||
        (lat - _loadedBanksLat!).abs() > 0.002 ||
        (lng - _loadedBanksLng!).abs() > 0.002;
    if (shouldReloadBanks) {
      _loadNearbyBanks(lat, lng, bloodGroup);
    }
  }

  Future<void> _loadNearbyBanks(double lat, double lng, String bloodGroup) async {
    if (_isCentroid(lat, lng)) return;
    _loadedBanksLat = lat;
    _loadedBanksLng = lng;
    if (mounted) setState(() => _banksLoading = true);
    try {
      final banks = await SupabaseService().getNearestBanks(
        lat: lat,
        lng: lng,
        bloodGroup: bloodGroup,
      );
      if (mounted) {
        setState(() {
          _nearbyBanks = banks;
          _banksLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Live tracking nearby banks load error: $e');
      if (mounted) setState(() => _banksLoading = false);
    }
  }

  Future<void> _callBank(String phone) async {
    final clean = phone.replaceAll(' ', '');
    if (clean.isEmpty) return;
    final uri = Uri.parse('tel:$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _callDonor(DonorCardModel donor) async {
    final phone = donor.phone?.trim();
    if (donor.isAccepted && donor.phoneRevealed && phone != null && phone.isNotEmpty) {
      final uri = Uri.parse('tel:${phone.replaceAll(' ', '')}');
      try {
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri);
          return;
        }
      } catch (_) {}
      if (mounted) showLiveTrackingPhoneFallback(context, donor.firstName, phone);
    } else {
      showDonorPrivacyNotice(context, donor.firstName);
    }
  }

  Future<void> _confirmDonation(String code) async {
    try {
      await SupabaseService().confirmBankDonation(code: code);
    } catch (e) {
      debugPrint('Confirm donation error: $e');
    }
    globalRequestFlow.clearActiveRequestId();
    if (mounted) showDonationConfirmedDialog(context, code);
  }

  @override
  Widget build(BuildContext context) {
    final centerPoint = LatLng(_data.hospitalLat, _data.hospitalLng);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: ScreenHeader(
        title: 'Request sent',
        showBackButton: true,
        onBackOverride: () => context.go('/'),
        trailing: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              border: Border.all(color: BrandColors.borderSubtle),
              borderRadius: BorderRadius.circular(BrandColors.radiusPill),
            ),
            child: const Text('EN', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          ),
          IconButton(
            onPressed: () => context.go('/'),
            icon: const Icon(Icons.close_rounded, size: 24, color: BrandColors.textSecondary),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            if (_data.isLoading && _isCentroid(_data.hospitalLat, _data.hospitalLng))
              Container(
                height: 260,
                color: BrandColors.surfaceSoft,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: BrandColors.primaryAction),
                      const SizedBox(height: 12),
                      Text(
                        'Locating hospital & nearby blood banks...',
                        style: BrandTypography.caption(color: BrandColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              )
            else
              LiveTrackingMapView(
                mapController: _mapController,
                centerPoint: centerPoint,
                currentRingKm: _data.currentRingKm,
                donors: _data.donors,
                nearbyBanks: _nearbyBanks,
                onCallDonor: _callDonor,
                onTapBank: (b) {
                  setState(() => _selectedBankId = b.id);
                  if (b.latitude != null && b.longitude != null) {
                    _mapController.move(LatLng(b.lat, b.lng), 14.0);
                  }
                },
                needUnits: _data.need,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: LiveTrackingDonorsSection(
                isLoading: _data.isLoading,
                bloodGroup: _data.bloodGroup,
                needUnits: _data.need,
                currentRingKm: _data.currentRingKm,
                hospitalName: _data.hospitalName,
                donors: _data.donors,
                onCallDonor: _callDonor,
                onConfirmDonation: _confirmDonation,
              ),
            ),
            if (!_isCentroid(_data.hospitalLat, _data.hospitalLng))
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nearest Blood Banks',
                      style: BrandTypography.title2(color: BrandColors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _banksLoading
                          ? 'Checking nearby blood banks via OpenStreetMap...'
                          : _nearbyBanks.isEmpty
                              ? 'No listed blood banks near ${_data.hospitalName}'
                              : 'Blood banks near ${_data.hospitalName} (${_nearbyBanks.length}) — call to verify stock',
                      style: BrandTypography.subhead(color: BrandColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    if (_banksLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: CircularProgressIndicator(color: BrandColors.primaryAction),
                        ),
                      )
                    else
                      ..._nearbyBanks.take(5).map((bank) => BankInventoryCard(
                            bank: bank,
                            isHighlighted: _selectedBankId == bank.id,
                            onCall: () => _callBank(bank.phone),
                          )),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
