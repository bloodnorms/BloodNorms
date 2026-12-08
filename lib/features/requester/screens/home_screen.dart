// ============================================================================
// BloodNorms | home_screen.dart
// Requester Home Screen — Original, Clean & Human-Centered Healthcare Design
// Designed for crisis clarity: Low cognitive load, immediate reassurance
// Thin screen composing modular feature widgets
// ============================================================================

import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/models/blood_bank_model.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_nav_bar.dart';
import '../../donor/services/donor_auth_service.dart';
import '../providers/request_flow_provider.dart';
import '../widgets/index.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<Locale> onLocaleChanged;
  final VoidCallback onToggleTheme;

  const HomeScreen({
    super.key,
    required this.onLocaleChanged,
    required this.onToggleTheme,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _registeredDonors = 0;
  int _bloodCenters = 0;
  int _campsOrganised = 0;
  bool _isLoadingStats = true;

  final MapController _mapController = MapController();
  double _lat = AppConstants.defaultLat;
  double _lng = AppConstants.defaultLng;
  bool _hasLocation = false;
  bool _isDetectingLocation = false;
  String _addressLabel = 'Detecting your location...';
  List<BloodBankModel> _nearbyBanks = const [];

  Map<String, dynamic>? _activeRequest;
  StreamSubscription? _activeRequestSub;

  @override
  void initState() {
    super.initState();
    final existing = globalRequestFlow.state;
    if (existing.hasResolvedLocation) {
      _lat = existing.lat;
      _lng = existing.lng;
      _hasLocation = true;
      _addressLabel = existing.placeLabel;
      _loadNearbyBanks(existing.lat, existing.lng);
    } else {
      _detectLocation();
    }
    _loadLiveStats();
    _checkActiveRequest();
  }

  Future<void> _detectLocation() async {
    if (mounted) {
      setState(() {
        _isDetectingLocation = true;
        _addressLabel = 'Detecting your GPS location...';
      });
    }
    try {
      final pos = await LocationService.getCurrentPosition();
      if (!mounted) return;
      if (pos != null) {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _hasLocation = true;
        try {
          _mapController.move(LatLng(_lat, _lng), 14.5);
        } catch (_) {}

        final resolved =
            await LocationService.reverseGeocode(pos.latitude, pos.longitude);
        if (!mounted) return;
        final label = (resolved != null && resolved.trim().isNotEmpty)
            ? resolved.trim()
            : 'Current GPS (${pos.latitude.toStringAsFixed(3)}, ${pos.longitude.toStringAsFixed(3)})';

        globalRequestFlow.setLocation(lat: _lat, lng: _lng, label: label);
        setState(() {
          _addressLabel = label;
          _isDetectingLocation = false;
        });
        _loadNearbyBanks(_lat, _lng);
      } else {
        setState(() {
          _isDetectingLocation = false;
          _addressLabel = 'Tap to select your city or hospital';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isDetectingLocation = false;
          _addressLabel = 'Tap to select your city or hospital';
        });
      }
    }
  }

  Future<void> _loadNearbyBanks(double lat, double lng) async {
    try {
      final banks = await SupabaseService().getNearestBanks(lat: lat, lng: lng);
      if (mounted) {
        setState(() => _nearbyBanks = banks.take(6).toList());
      }
    } catch (_) {}
  }

  Future<void> _checkActiveRequest() async {
    try {
      final activeId = await globalRequestFlow.loadActiveRequestIdFromStorage();
      if (activeId != null && activeId.isNotEmpty) {
        final req = await SupabaseService().getRequest(activeId);
        if (mounted && req != null) {
          setState(() {
            _activeRequest = req;
          });

          if (req['status'] == 'searching') {
            _activeRequestSub =
                SupabaseService().streamRequest(activeId).listen(
              (row) {
                if (!mounted || row == null) return;
                setState(() {
                  _activeRequest = row;
                });
              },
              onError: (_) {},
            );
          }
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _activeRequestSub?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadLiveStats() async {
    try {
      final stats = await SupabaseService().getPlatformStats();
      if (mounted) {
        setState(() {
          _registeredDonors = stats['donors'] ?? 0;
          _bloodCenters = stats['banks'] ?? 0;
          _campsOrganised = stats['camps'] ?? 0;
          _isLoadingStats = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingStats = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.background,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // 1. Rapido-style Top Auto-Detected Live Map + Floating Controls
          HomeMapHeader(
            mapController: _mapController,
            centerPoint: LatLng(_lat, _lng),
            hasLocation: _hasLocation,
            isDetecting: _isDetectingLocation,
            onRefreshLocation: _detectLocation,
            onOpenMenu: () => HomeNavigationDrawer.show(context),
            onOpenLanguageModal: () => HomeNavigationDrawer.showLanguageModal(
              context,
              onLocaleChanged: widget.onLocaleChanged,
            ),
          ),

          // 2. Clean White Sheet Content
          Container(
            decoration: const BoxDecoration(
              color: BrandColors.background,
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              border: Border(
                top: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: BrandColors.borderStrong,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Active Emergency Card or Closed Banner
                if (_activeRequest != null) ...[
                  if (_activeRequest!['status'] == 'searching')
                    ActiveEmergencyCard(
                      activeRequest: _activeRequest!,
                      onSearchStopped: () {
                        setState(() => _activeRequest = null);
                      },
                    )
                  else
                    ClosedRequestBanner(
                      activeRequest: _activeRequest!,
                      onDismiss: () {
                        globalRequestFlow.clearActiveRequestId();
                        setState(() => _activeRequest = null);
                      },
                    ),
                  const SizedBox(height: 14),
                ],

                // Location Confirmation + Single "Find Blood" Button + 4 Explore Cards
                HeroCard(
                  activeRequest: _activeRequest,
                  addressLabel: _addressLabel,
                  hasLocation: _hasLocation,
                  isDetectingLocation: _isDetectingLocation,
                  onChangeLocation: () async {
                    await context.push('/location');
                    if (!mounted) return;
                    final updated = globalRequestFlow.state;
                    if (updated.hasResolvedLocation) {
                      setState(() {
                        _lat = updated.lat;
                        _lng = updated.lng;
                        _hasLocation = true;
                        _addressLabel = updated.placeLabel;
                      });
                      try {
                        _mapController.move(LatLng(_lat, _lng), 14.5);
                      } catch (_) {}
                      _loadNearbyBanks(_lat, _lng);
                    }
                  },
                ),
                const SizedBox(height: 20),

                // Nearby Blood Banks (Rapido vertical list style)
                if (_nearbyBanks.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Nearby Blood Banks',
                        style: BrandTypography.title(
                                color: BrandColors.textPrimary)
                            .copyWith(
                                fontSize: 15.5, fontWeight: FontWeight.w700),
                      ),
                      GestureDetector(
                        onTap: () => context.push('/b'),
                        child: Text(
                          'See All',
                          style: BrandTypography.caption(
                            color: BrandColors.primaryAction,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ..._nearbyBanks.take(3).map(
                        (bank) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => context.push('/b'),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: BrandColors.surfaceSoft,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: BrandColors.borderSubtle,
                                  width: 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: BrandColors.background,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: BrandColors.borderSubtle,
                                      ),
                                    ),
                                    child: const Icon(
                                      CupertinoIcons.building_2_fill,
                                      size: 17,
                                      color: BrandColors.iosBlue,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          bank.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: BrandTypography.label(
                                            color: BrandColors.textPrimary,
                                          ).copyWith(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${bank.distanceKm.toStringAsFixed(1)} km away${bank.is24x7 ? ' • Open 24/7' : ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: BrandTypography.caption(
                                            color: BrandColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    CupertinoIcons.chevron_right,
                                    size: 16,
                                    color: BrandColors.textMuted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  const SizedBox(height: 12),
                ],

                // Immediate Assistance: WhatsApp & Helpline Call
                const ImmediateAssistanceRow(),
                const SizedBox(height: 14),

                // Voluntary & Free Advisory Notice
                const AdvisoryNoticeCard(),
                const SizedBox(height: 14),

                // Live Stats Counter
                PlatformStatsCard(
                  registeredDonors: _registeredDonors,
                  bloodCenters: _bloodCenters,
                  campsOrganised: _campsOrganised,
                  isLoading: _isLoadingStats,
                ),
                const SizedBox(height: 18),

                // Voluntary Campaign & Rapido-Style #BloodNorms Heritage Footer
                const CampaignAndCoverageFooter(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: AppNavBar(
        currentIndex: 0,
        onTap: (index) async {
          if (index == 1) {
            context.push('/b');
          } else if (index == 2) {
            context.push('/donor/camps');
          } else if (index == 3) {
            final isAuthed = await DonorAuthService.isAuthenticated();
            if (!context.mounted) return;
            context.push(isAuthed ? '/donor' : '/donor/login');
          }
        },
        items: const [
          DuoNavItem(
            icon: CupertinoIcons.location,
            activeIcon: CupertinoIcons.location_fill,
            label: 'Find',
          ),
          DuoNavItem(
            icon: CupertinoIcons.building_2_fill,
            activeIcon: CupertinoIcons.building_2_fill,
            label: 'Banks',
          ),
          DuoNavItem(
            icon: CupertinoIcons.calendar,
            activeIcon: CupertinoIcons.calendar_today,
            label: 'Camps',
          ),
          DuoNavItem(
            icon: CupertinoIcons.person,
            activeIcon: CupertinoIcons.person_fill,
            label: 'Donor',
          ),
        ],
      ),
    );
  }
}
