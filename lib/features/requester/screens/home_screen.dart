// ============================================================================
// BloodNorms | home_screen.dart
// Requester Home Screen — Original, Clean & Human-Centered Healthcare Design
// Designed for crisis clarity: Low cognitive load, immediate reassurance
// Thin screen composing modular feature widgets
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'dart:async';
import 'package:flutter/gestures.dart';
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
import '../../../shared/widgets/rapido_motion.dart';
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

  final ScrollController _scrollCtrl = ScrollController();
  bool _isMapExpanded = false;
  bool _pointerStartedOnMap = false;
  double _pullAccumY = 0.0;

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

        final resolved = await LocationService.reverseGeocode(
          pos.latitude,
          pos.longitude,
        );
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
            _activeRequestSub = SupabaseService()
                .streamRequest(activeId)
                .listen((row) {
                  if (!mounted || row == null) return;
                  setState(() {
                    _activeRequest = row;
                  });
                }, onError: (_) {});
          }
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _activeRequestSub?.cancel();
    _scrollCtrl.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _openLocationPicker() async {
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
  }

  void _toggleMapExpansion() {
    setState(() => _isMapExpanded = !_isMapExpanded);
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
      body: LayoutBuilder(
        builder: (context, constraints) {
          final totalH = constraints.maxHeight;
          final compactMapH = (totalH * 0.29).clamp(210.0, 260.0);
          final expandedMapH = (totalH * 0.56).clamp(350.0, 480.0);
          final currentMapH = _isMapExpanded ? expandedMapH : compactMapH;

          return Listener(
            onPointerMove: (event) {
              if (_pointerStartedOnMap) return;
              final atTop =
                  !_scrollCtrl.hasClients || _scrollCtrl.offset <= 2.0;
              if (!atTop) return;

              if (!_isMapExpanded && event.delta.dy > 0) {
                _pullAccumY += event.delta.dy;
                if (_pullAccumY > 28) {
                  _pullAccumY = 0;
                  setState(() => _isMapExpanded = true);
                }
              } else if (_isMapExpanded && event.delta.dy < 0) {
                _pullAccumY += event.delta.dy;
                if (_pullAccumY < -18) {
                  _pullAccumY = 0;
                  setState(() => _isMapExpanded = false);
                }
              }
            },
            onPointerUp: (_) {
              _pointerStartedOnMap = false;
              _pullAccumY = 0;
            },
            onPointerCancel: (_) {
              _pointerStartedOnMap = false;
              _pullAccumY = 0;
            },
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: const {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                  PointerDeviceKind.stylus,
                },
              ),
              child: SingleChildScrollView(
                controller: _scrollCtrl,
                physics: const ClampingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Expandable Live Map Header that ALSO scrolls smoothly off-screen as user scrolls
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      height: currentMapH + 22,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            bottom: 18,
                            child: Listener(
                              onPointerDown: (_) => _pointerStartedOnMap = true,
                              child: HomeMapHeader(
                                mapController: _mapController,
                                centerPoint: LatLng(_lat, _lng),
                                hasLocation: _hasLocation,
                                isDetecting: _isDetectingLocation,
                                addressLabel: _addressLabel,
                                onEditLocation: _openLocationPicker,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _toggleMapExpansion,
                              child: Container(
                                height: 28,
                                decoration: const BoxDecoration(
                                  color: BrandColors.background,
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(24),
                                  ),
                                  border: Border(
                                    top: BorderSide(
                                      color: BrandColors.borderSubtle,
                                      width: 1.0,
                                    ),
                                  ),
                                ),
                                child: Center(
                                  child: Container(
                                    width: 38,
                                    height: 4.5,
                                    decoration: BoxDecoration(
                                      color: BrandColors.borderStrong,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 2. Full-Page Scrollable White Content Surface
                    Container(
                      color: BrandColors.background,
                      padding: const EdgeInsets.fromLTRB(18, 2, 18, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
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

                          // Location Prompt + Fully-Rounded "Find Blood" CTA Pill
                          HeroCard(
                            activeRequest: _activeRequest,
                            addressLabel: _addressLabel,
                            hasLocation: _hasLocation,
                            isDetectingLocation: _isDetectingLocation,
                            onChangeLocation: _openLocationPicker,
                          ),
                          const SizedBox(height: 20),

                          // Nearby Blood Banks (Clean Rapido Grouped List)
                          if (_nearbyBanks.isNotEmpty) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Nearby Blood Banks',
                                  style: BrandTypography.title(
                                    color: BrandColors.brandInk,
                                  ).copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                RapidoTapBounce(
                                  scaleDown: 0.94,
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => context.push('/b'),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    child: Text(
                                      'See All',
                                      style: BrandTypography.caption(
                                        color: BrandColors.primaryAction,
                                      ).copyWith(fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: BoxDecoration(
                                color: BrandColors.background,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: BrandColors.borderSubtle,
                                  width: 1.0,
                                ),
                              ),
                              child: Column(
                                children: List.generate(
                                  _nearbyBanks.take(3).length,
                                  (idx) {
                                    final bank = _nearbyBanks[idx];
                                    final isLast =
                                        idx ==
                                        _nearbyBanks.take(3).length - 1;
                                    return Column(
                                      children: [
                                        InkWell(
                                          borderRadius: BorderRadius.vertical(
                                            top: idx == 0
                                                ? const Radius.circular(16)
                                                : Radius.zero,
                                            bottom: isLast
                                                ? const Radius.circular(16)
                                                : Radius.zero,
                                          ),
                                          onTap: () => context.push('/b'),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 13,
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.local_hospital_rounded,
                                                  size: 20,
                                                  color: BrandColors
                                                      .textSecondary,
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        bank.name,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style:
                                                            BrandTypography.label(
                                                              color: BrandColors
                                                                  .brandInk,
                                                            ).copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              fontSize: 13.5,
                                                            ),
                                                      ),
                                                      const SizedBox(
                                                        height: 2,
                                                      ),
                                                      Text(
                                                        '${bank.distanceKm.toStringAsFixed(1)} km away${bank.is24x7 ? ' • Open 24/7' : ''}',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style:
                                                            BrandTypography.caption(
                                                              color: BrandColors
                                                                  .textSecondary,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                const Icon(
                                                  Iconsax.arrow_right_3,
                                                  size: 16,
                                                  color: BrandColors.textMuted,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        if (!isLast)
                                          const Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                            child: Divider(
                                              height: 1,
                                              thickness: 1,
                                              color: BrandColors.surfaceSoft,
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Immediate Assistance: WhatsApp & Helpline Call
                          const RapidoEntrance(
                            index: 1,
                            child: ImmediateAssistanceRow(),
                          ),
                          const SizedBox(height: 14),

                          // Voluntary & Free Advisory Notice
                          const RapidoEntrance(
                            index: 2,
                            child: AdvisoryNoticeCard(),
                          ),
                          const SizedBox(height: 14),

                          // Live Stats Counter
                          RapidoEntrance(
                            index: 3,
                            child: PlatformStatsCard(
                              registeredDonors: _registeredDonors,
                              bloodCenters: _bloodCenters,
                              campsOrganised: _campsOrganised,
                              isLoading: _isLoadingStats,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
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
            icon: Icons.near_me_rounded,
            activeIcon: Icons.near_me_rounded,
            label: 'Find',
          ),
          DuoNavItem(
            icon: Icons.local_hospital_rounded,
            activeIcon: Icons.local_hospital_rounded,
            label: 'Banks',
          ),
          DuoNavItem(
            icon: Icons.calendar_month_rounded,
            activeIcon: Icons.calendar_month_rounded,
            label: 'Camps',
          ),
          DuoNavItem(
            icon: Icons.person_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Donor',
          ),
        ],
      ),
    );
  }
}
