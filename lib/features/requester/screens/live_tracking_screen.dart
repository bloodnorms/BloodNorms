// ============================================================================
// BloodNorms | live_tracking_screen.dart
// Live tracking screen matching pure reference with Map & Accepted Donors
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/i18n/app_localizations.dart';
import '../../../shared/models/blood_bank_model.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/donor_radar_card.dart';
import '../../../shared/widgets/screen_header.dart';
import '../controllers/live_tracking_controller.dart';
import '../providers/request_flow_provider.dart';
import '../widgets/bank_inventory_card.dart';
import '../widgets/live_tracking_bottom_bar.dart';
import '../widgets/live_tracking_contact_dialogs.dart';
import '../widgets/live_tracking_donors_section.dart';
import '../widgets/live_tracking_fulfillment_dialogs.dart';
import '../widgets/live_tracking_map_view.dart';
import '../widgets/live_tracking_metrics_row.dart';
import '../widgets/live_tracking_status_header.dart';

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
  bool _showMap = true;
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
      initialRequesterPhone: f.requesterPhone,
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

  Future<void> _geocodeFallbackHospital(
    String hospitalName,
    String bloodGroup,
  ) async {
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
    final moved =
        _lastCenteredLat == null ||
        (lat - _lastCenteredLat!).abs() > 0.0005 ||
        (lng - _lastCenteredLng!).abs() > 0.0005;
    if (moved) {
      _lastCenteredLat = lat;
      _lastCenteredLng = lng;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_showMap) return;
        try {
          _mapController.move(LatLng(lat, lng), 13.2);
        } catch (_) {}
      });
    }

    final shouldReloadBanks =
        _loadedBanksLat == null ||
        (lat - _loadedBanksLat!).abs() > 0.002 ||
        (lng - _loadedBanksLng!).abs() > 0.002;
    if (shouldReloadBanks) {
      _loadNearbyBanks(lat, lng, bloodGroup);
    }
  }

  Future<void> _loadNearbyBanks(
    double lat,
    double lng,
    String bloodGroup,
  ) async {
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
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _callDonor(DonorCardModel donor) async {
    final phone = donor.phone?.trim();
    if (donor.isAccepted &&
        donor.phoneRevealed &&
        phone != null &&
        phone.isNotEmpty) {
      final uri = Uri.parse('tel:${phone.replaceAll(' ', '')}');
      try {
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri);
          return;
        }
      } catch (_) {}
      if (mounted)
        showLiveTrackingPhoneFallback(context, donor.firstName, phone);
    } else {
      showDonorPrivacyNotice(context, donor.firstName);
    }
  }

  Future<void> _confirmDonation(String code) async {
    final result = await SupabaseService().confirmBankDonation(code: code);
    if (!mounted) return;
    if (result['ok'] == true) {
      globalRequestFlow.clearActiveRequestId();
      showDonationConfirmedDialog(context, code);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['error']?.toString() ??
                'Invalid or expired donor pass code.',
          ),
          backgroundColor: BrandColors.statusError,
        ),
      );
    }
  }

  Future<void> _handleGotBlood(String reason) async {
    final ok = await SupabaseService().closeRequest(
      widget.requestId,
      outcome: reason,
      status: 'fulfilled',
    );
    if (!mounted) return;
    if (ok) {
      globalRequestFlow.clearActiveRequestId();
      showRequestCompletedDialog(context, reason);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not update request outcome. Check your connection and try again.',
          ),
          backgroundColor: BrandColors.statusError,
        ),
      );
    }
  }

  Future<void> _handleStopSearch() async {
    final ok = await SupabaseService().closeRequest(
      widget.requestId,
      outcome: 'cancelled_by_requester',
      status: 'cancelled',
    );
    if (!mounted) return;
    if (ok) {
      globalRequestFlow.clearActiveRequestId();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Search cancelled and contacted donors notified.'),
          backgroundColor: BrandColors.primaryAction,
        ),
      );
      context.go('/');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Failed to cancel request. Check your connection and try again.',
          ),
          backgroundColor: BrandColors.statusError,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final centerPoint = LatLng(_data.hospitalLat, _data.hospitalLng);
    final loc = AppLocalizations.of(context);
    final langCode = loc.locale.languageCode.toUpperCase();

    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: ScreenHeader(
        title: 'Live Emergency Search',
        showBackButton: true,
        onBackOverride: () => context.go('/'),
        trailing: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: BrandColors.background,
              border: Border.all(color: BrandColors.borderSubtle),
              borderRadius: BorderRadius.circular(BrandColors.radiusPill),
            ),
            child: Text(
              langCode,
              style: const TextStyle(
                fontFamily: BrandTypography.fontFamily,
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: BrandColors.textPrimary,
              ),
            ),
          ),
          IconButton(
            onPressed: () => context.go('/'),
            icon: const Icon(
              Iconsax.close_circle,
              size: 20,
              color: BrandColors.textSecondary,
            ),
          ),
        ],
      ),
      bottomNavigationBar: LiveTrackingBottomBar(
        isClosed: _data.isClosed,
        gotBloodLabel: loc.t('live.got'),
        stopLabel: loc.t('live.stop'),
        onReturnHome: () => context.go('/'),
        onGotBlood: () => showGotBloodSheet(
          context: context,
          onSelectedReason: _handleGotBlood,
        ),
        onStopSearch: () => showStopSearchDialog(
          context: context,
          onConfirmStop: _handleStopSearch,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            if (_showMap) ...[
              if (_data.isLoading &&
                  _isCentroid(_data.hospitalLat, _data.hospitalLng))
                Container(
                  height: 260,
                  color: BrandColors.surfaceSoft,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(
                          color: BrandColors.primaryAction,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Locating hospital & nearby blood banks...',
                          style: BrandTypography.caption(
                            color: BrandColors.textSecondary,
                          ),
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
            ] else
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: DonorRadarCard(
                  currentRingKm: _data.currentRingKm,
                  contactedCount: _data.contacted,
                  acceptedCount: _data.accepted,
                  needUnits: _data.need,
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: LiveTrackingStatusHeader(
                isClosed: _data.isClosed,
                closedStatus: _data.closedStatus,
                closedOutcome: _data.closedOutcome,
                bloodGroup: _data.bloodGroup,
                hospitalName: _data.hospitalName,
                showMap: _showMap,
                onToggleView: () => setState(() => _showMap = !_showMap),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: LiveTrackingMetricsRow(
                contactedCount: _data.contacted,
                acceptedCount: _data.accepted,
                needUnits: _data.need,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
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
                      style: BrandTypography.title2(
                        color: BrandColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _banksLoading
                          ? 'Checking nearby blood banks via OpenStreetMap...'
                          : _nearbyBanks.isEmpty
                          ? 'No listed blood banks near ${_data.hospitalName}'
                          : 'Blood banks near ${_data.hospitalName} (${_nearbyBanks.length}) — call to verify stock',
                      style: BrandTypography.subhead(
                        color: BrandColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_banksLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: BrandColors.primaryAction,
                          ),
                        ),
                      )
                    else
                      ..._nearbyBanks
                          .take(5)
                          .map(
                            (bank) => BankInventoryCard(
                              bank: bank,
                              isHighlighted: _selectedBankId == bank.id,
                              onCall: () => _callBank(bank.phone),
                            ),
                          ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
