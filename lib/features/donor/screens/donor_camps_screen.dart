// ============================================================================
// BloodNorms | donor_camps_screen.dart
// Blood Donation Camps Screen — Thin Screen Composing DonorCampCard & Filter Header
// Dynamic city filtering, distance sorting, travel zone badges
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_nav_bar.dart';
import '../../../shared/widgets/screen_header.dart';
import '../services/donor_auth_service.dart';
import '../widgets/donor_camp_card.dart';
import '../widgets/donor_camp_directions_sheet.dart';
import '../widgets/donor_camps_city_sheet.dart';
import '../widgets/donor_camps_empty_card.dart';
import '../widgets/donor_camps_filter_header.dart';

class DonorCampsScreen extends StatefulWidget {
  const DonorCampsScreen({super.key});

  @override
  State<DonorCampsScreen> createState() => _DonorCampsScreenState();
}

class _DonorCampsScreenState extends State<DonorCampsScreen> {
  static const _supportedCities = [
    'All',
    'Hyderabad',
    'Bengaluru',
    'Chennai',
    'Mumbai',
    'Delhi',
    'Visakhapatnam',
    'Vijayawada',
    'Kakinada',
    'Rajahmundry',
  ];

  final Set<String> _joinedCampIds = {};
  Map<String, int> _signupCounts = {};
  List<CampModel> _allCamps = [];
  bool _isLoading = true;
  String? _loadError;
  String? _donorId;
  String _selectedCity = 'All';
  double _selectedRadiusKm = 100.0;
  double _donorLat = AppConstants.defaultLat;
  double _donorLng = AppConstants.defaultLng;
  double _donorTravelRadius = 15.0;
  bool _isAway = false;

  @override
  void initState() {
    super.initState();
    _loadDonorLocationAndCamps();
  }

  Future<void> _loadDonorLocationAndCamps() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final isAuthed = await DonorAuthService.isAuthenticated();
      _donorId = isAuthed ? prefs.getString(DonorAuthService.kDonorIdKey) : null;
      final locPrefs = (_donorId != null && _donorId!.isNotEmpty)
          ? await SupabaseService().getDonorLocationPreferences(_donorId!)
          : <String, dynamic>{};
      final cityPref = locPrefs['city']?.toString() ?? '';
      await _resolveCityCoordinates(cityPref);

      final results = await SupabaseService().getCamps();
      final counts = await SupabaseService().getCampSignupCounts();
      final joined = (_donorId != null && _donorId!.isNotEmpty)
          ? await SupabaseService().getDonorJoinedCampIds(_donorId!)
          : <String>{};

      if (mounted) {
        setState(() {
          _allCamps = results;
          _signupCounts = counts;
          _selectedCity = cityPref.isNotEmpty ? cityPref : 'All';
          _donorTravelRadius =
              (locPrefs['travel_radius_km'] as num?)?.toDouble() ?? 15.0;
          _isAway = locPrefs['is_away'] == true;
          _joinedCampIds.clear();
          _joinedCampIds.addAll(joined);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _loadError = 'Unable to load blood camps. Pull down to retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _resolveCityCoordinates(String city) async {
    if (city.isNotEmpty && city != 'All') {
      final hits = await LocationService.searchPlace(city);
      if (hits.isNotEmpty) {
        _donorLat = hits.first.lat;
        _donorLng = hits.first.lng;
        return;
      }
    }
    final pos = await LocationService.getCurrentPosition();
    if (pos != null) {
      _donorLat = pos.latitude;
      _donorLng = pos.longitude;
    }
  }

  Future<void> _toggleJoin(String id) async {
    final isAuthed = await DonorAuthService.isAuthenticated();
    if (!isAuthed || _donorId == null || _donorId!.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please sign in as a donor to register for a donation camp.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.push('/donor/login');
      return;
    }
    final willJoin = !_joinedCampIds.contains(id);
    setState(() {
      if (willJoin) {
        _joinedCampIds.add(id);
        _signupCounts[id] = (_signupCounts[id] ?? 0) + 1;
      } else {
        _joinedCampIds.remove(id);
        final cur = _signupCounts[id] ?? 0;
        _signupCounts[id] = cur > 0 ? cur - 1 : 0;
      }
    });

    final ok = willJoin
        ? await SupabaseService().joinCamp(campId: id, donorId: _donorId)
        : await SupabaseService().leaveCamp(campId: id, donorId: _donorId);

    if (!mounted) return;
    if (!ok) {
      // Revert optimistic state on backend failure
      setState(() {
        if (willJoin) {
          _joinedCampIds.remove(id);
          final cur = _signupCounts[id] ?? 0;
          _signupCounts[id] = cur > 0 ? cur - 1 : 0;
        } else {
          _joinedCampIds.add(id);
          _signupCounts[id] = (_signupCounts[id] ?? 0) + 1;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not update camp registration. Please try again.',
          ),
          backgroundColor: BrandColors.statusError,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          willJoin
              ? 'Registered for camp! You will receive reminders before start.'
              : 'Camp registration cancelled.',
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _openCityPicker() {
    showDonorCampsCitySheet(
      context: context,
      selectedCity: _selectedCity,
      supportedCities: _supportedCities,
      onCitySelected: (city) async {
        await _resolveCityCoordinates(city);
        if (!mounted) return;
        setState(() {
          _selectedCity = city;
        });
      },
    );
  }

  List<Map<String, dynamic>> _getFilteredCamps() {
    return _allCamps
        .map(
          (camp) => {
            'camp': camp,
            'distance': SupabaseService().calculateHaversineDistanceKm(
              _donorLat,
              _donorLng,
              camp.lat,
              camp.lng,
            ),
          },
        )
        .where((item) {
          final camp = item['camp'] as CampModel;
          final dist = item['distance'] as double;
          final matchesCity =
              _selectedCity == 'All' ||
              camp.city.toLowerCase() == _selectedCity.toLowerCase();
          final withinRadius =
              (_selectedCity == 'All' &&
                  _donorLat == AppConstants.defaultLat &&
                  _donorLng == AppConstants.defaultLng) ||
              (dist <= _selectedRadiusKm);
          return matchesCity && withinRadius;
        })
        .toList()
      ..sort(
        (a, b) => (a['distance'] as double).compareTo(b['distance'] as double),
      );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _getFilteredCamps();

    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: const ScreenHeader(
        title: 'Donation Camps',
        showBackButton: true,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: RefreshIndicator(
          color: BrandColors.primaryAction,
          onRefresh: _loadDonorLocationAndCamps,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            children: [
              DonorCampsFilterHeader(
                isAway: _isAway,
                selectedCity: _selectedCity,
                selectedRadiusKm: _selectedRadiusKm,
                onOpenCityPicker: _openCityPicker,
                onRadiusChanged: (r) => setState(() => _selectedRadiusKm = r),
              ),
              const SizedBox(height: 16),
              Text(
                'Upcoming Drives (${filtered.length})',
                style: BrandTypography.title(color: BrandColors.textPrimary),
              ),
              const SizedBox(height: 14),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                    child: CircularProgressIndicator(color: BrandColors.red),
                  ),
                )
              else if (_loadError != null)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(
                        _loadError!,
                        style: BrandTypography.body(
                          color: BrandColors.statusError,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: _loadDonorLocationAndCamps,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (filtered.isEmpty)
                DonorCampsEmptyCard(
                  selectedCity: _selectedCity,
                  selectedRadiusKm: _selectedRadiusKm,
                  onViewAll: () => setState(() {
                    _selectedCity = 'All';
                    _selectedRadiusKm = 100.0;
                  }),
                )
              else
                ...filtered.map((item) {
                  final camp = item['camp'] as CampModel;
                  final distKm = item['distance'] as double;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: DonorCampCard(
                      camp: camp,
                      distanceKm: distKm,
                      donorTravelRadius: _donorTravelRadius,
                      isJoined: _joinedCampIds.contains(camp.id),
                      baseRegistered: _signupCounts[camp.id] ?? 0,
                      onToggleJoin: () => _toggleJoin(camp.id),
                      onOpenDirections: () => showDonorCampDirectionsSheet(
                        context: context,
                        camp: camp,
                        distKm: distKm,
                        donorTravelRadius: _donorTravelRadius,
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const MainAppNavBar(currentIndex: 2),
    );
  }
}
