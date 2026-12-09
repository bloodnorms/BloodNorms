// ============================================================================
// BloodNorms | location_screen.dart
// Pan-India Location Selection Screen — Live GPS, Search Any Place & Map Pin
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/i18n/app_localizations.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/widgets/rapido_motion.dart';
import '../../../shared/widgets/screen_header.dart';
import '../providers/request_flow_provider.dart';
import '../widgets/location_confirm_bottom_bar.dart';
import '../widgets/location_map_view.dart';
import '../widgets/location_search_header.dart';

class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key});

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  late final MapController _mapController;
  late LatLng _currentPoint;
  String _placeLabel = 'Select location in India';
  bool _isLoadingGps = false;
  final TextEditingController _searchController = TextEditingController();

  final List<Map<String, dynamic>> _quickLocations = const [
    {'name': 'Hyderabad', 'lat': 17.3850, 'lng': 78.4867},
    {'name': 'Bengaluru', 'lat': 12.9716, 'lng': 77.5946},
    {'name': 'Chennai', 'lat': 13.0827, 'lng': 80.2707},
    {'name': 'Mumbai', 'lat': 19.0760, 'lng': 72.8777},
    {'name': 'Delhi', 'lat': 28.6139, 'lng': 77.2090},
    {'name': 'Visakhapatnam', 'lat': 17.6868, 'lng': 83.2185},
    {'name': 'Vijayawada', 'lat': 16.5062, 'lng': 80.6480},
    {'name': 'Rajahmundry', 'lat': 17.0005, 'lng': 81.7820},
  ];

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _currentPoint = LatLng(
      globalRequestFlow.state.lat,
      globalRequestFlow.state.lng,
    );
    _placeLabel = globalRequestFlow.state.placeLabel;

    // Auto-detect GPS when opening location picker without an already-pinned spot
    if (_currentPoint.latitude == AppConstants.defaultLat &&
        _currentPoint.longitude == AppConstants.defaultLng) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _useMyLocation());
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _safeMove(LatLng point, double zoom) {
    if (!mounted) return;
    try {
      _mapController.move(point, zoom);
    } catch (_) {}
  }

  Future<void> _useMyLocation() async {
    setState(() => _isLoadingGps = true);
    try {
      final pos = await LocationService.getCurrentPosition();
      if (!mounted) return;
      setState(() => _isLoadingGps = false);

      if (pos != null) {
        final point = LatLng(pos.latitude, pos.longitude);
        setState(() {
          _currentPoint = point;
          _placeLabel = 'Resolving GPS address...';
        });
        _safeMove(point, 14.0);

        final resolved = await LocationService.reverseGeocode(
          pos.latitude,
          pos.longitude,
        );
        if (mounted) {
          setState(() {
            _placeLabel =
                resolved ??
                'GPS (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})';
          });
          globalRequestFlow.setLocation(
            lat: point.latitude,
            lng: point.longitude,
            label: _placeLabel,
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'GPS unavailable. Search your hospital, city, or pincode above.',
            ),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingGps = false);
      }
    }
  }

  void _selectQuickLocation(Map<String, dynamic> loc) {
    final point = LatLng(loc['lat'] as double, loc['lng'] as double);
    setState(() {
      _currentPoint = point;
      _placeLabel = '${loc['name']}, India';
    });
    _safeMove(point, 12.5);
    globalRequestFlow.setLocation(
      lat: point.latitude,
      lng: point.longitude,
      label: _placeLabel,
    );
  }

  Future<void> _onSearchSubmitted(String query) async {
    final clean = query.trim();
    if (clean.length < 2) return;
    try {
      final results = await LocationService.searchPlace(clean);
      if (!mounted) return;

      if (results.isNotEmpty) {
        final best = results.first;
        final point = LatLng(best.lat, best.lng);
        setState(() {
          _currentPoint = point;
          _placeLabel = best.displayName;
        });
        _safeMove(point, 14.0);
        globalRequestFlow.setLocation(
          lat: point.latitude,
          lng: point.longitude,
          label: _placeLabel,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No exact match found for "$clean". Try adding city or pincode.',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Location search failed. Check connection and try again.',
          ),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: ScreenHeader(title: loc.t('loc.use'), showBackButton: true),
      body: SafeArea(
        child: Column(
          children: [
            const RapidoStepTracker(
              currentStep: 3,
              totalSteps: 5,
              label: 'Confirm hospital location or area',
            ),
            LocationSearchHeader(
              searchController: _searchController,
              hintText: 'Search hospital, city, area, or 6-digit pincode',
              quickLocations: _quickLocations,
              onSearchSubmitted: _onSearchSubmitted,
              onSelectQuickLocation: _selectQuickLocation,
            ),
            Expanded(
              child: LocationMapView(
                mapController: _mapController,
                currentPoint: _currentPoint,
                isLoadingGps: _isLoadingGps,
                gpsButtonLabel: loc.t('loc.use'),
                onMapTap: (point) async {
                  setState(() {
                    _currentPoint = point;
                    _placeLabel = 'Resolving OpenStreetMap address...';
                  });
                  final resolved = await LocationService.reverseGeocode(
                    point.latitude,
                    point.longitude,
                  );
                  if (mounted) {
                    setState(() {
                      _placeLabel =
                          resolved ??
                          'Pinned: ${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}';
                    });
                    globalRequestFlow.setLocation(
                      lat: point.latitude,
                      lng: point.longitude,
                      label: _placeLabel,
                    );
                  }
                },
                onUseMyLocation: _useMyLocation,
              ),
            ),
            LocationConfirmBottomBar(placeLabel: _placeLabel),
          ],
        ),
      ),
    );
  }
}
