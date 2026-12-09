// ============================================================================
// BloodNorms | banks_list_screen.dart
// Nearest Blood Banks list with Interactive Map — Thin Screen Composing Map & Cards
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/constants/blood_groups.dart';
import '../../../shared/i18n/app_localizations.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/speech_bubble.dart';
import '../providers/request_flow_provider.dart';
import '../widgets/bank_inventory_card.dart';
import '../widgets/banks_map_widget.dart';

class BanksListScreen extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final String? initialPlace;
  final String? initialBloodGroup;

  const BanksListScreen({
    super.key,
    this.initialLat,
    this.initialLng,
    this.initialPlace,
    this.initialBloodGroup,
  });

  @override
  State<BanksListScreen> createState() => _BanksListScreenState();
}

class _BanksListScreenState extends State<BanksListScreen> {
  List<BloodBankModel> _banks = [];
  bool _isLoading = true;
  String? _loadError;
  late final MapController _mapController;
  final TextEditingController _searchController = TextEditingController();
  int? _selectedBankIndex;
  late double _centerLat;
  late double _centerLng;
  late String _activePlaceLabel;

  bool get _isCentroid =>
      (_centerLat - AppConstants.defaultLat).abs() < 0.001 &&
      (_centerLng - AppConstants.defaultLng).abs() < 0.001;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();

    final flow = globalRequestFlow.state;
    if (widget.initialLat != null && widget.initialLng != null) {
      _centerLat = widget.initialLat!;
      _centerLng = widget.initialLng!;
      _activePlaceLabel = (widget.initialPlace?.trim().isNotEmpty == true)
          ? widget.initialPlace!.trim()
          : 'Selected Area';
      globalRequestFlow.setLocation(
        lat: _centerLat,
        lng: _centerLng,
        label: _activePlaceLabel,
      );
      final parsedBg = BloodGroup.fromString(widget.initialBloodGroup);
      if (parsedBg != null) {
        globalRequestFlow.setBloodGroup(parsedBg);
      }
      _loadBanksForCenter();
    } else {
      _centerLat = flow.lat;
      _centerLng = flow.lng;
      _activePlaceLabel = flow.placeLabel;
      if (_isCentroid) {
        _resolveGpsThenLoad();
      } else {
        _loadBanksForCenter();
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _resolveGpsThenLoad() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final pos = await LocationService.getCurrentPosition();
      if (pos != null && mounted) {
        _centerLat = pos.latitude;
        _centerLng = pos.longitude;
        final label = await LocationService.reverseGeocode(
          pos.latitude,
          pos.longitude,
        );
        _activePlaceLabel = (label != null && label.isNotEmpty)
            ? label
            : 'Current GPS Location';
        globalRequestFlow.setLocation(
          lat: _centerLat,
          lng: _centerLng,
          label: _activePlaceLabel,
        );
      }
    } catch (_) {}
    await _loadBanksForCenter();
  }

  Future<void> _searchPlace(String query) async {
    final q = query.trim();
    if (q.length < 2) return;
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final places = await LocationService.searchPlace(q);
      if (!mounted) return;
      if (places.isNotEmpty) {
        final first = places.first;
        _centerLat = first.lat;
        _centerLng = first.lng;
        _activePlaceLabel = first.displayName.split(',').take(2).join(', ');
        _selectedBankIndex = null;
        globalRequestFlow.setLocation(
          lat: _centerLat,
          lng: _centerLng,
          label: _activePlaceLabel,
        );
        await _loadBanksForCenter();
      } else {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not locate "$q". Try hospital + city or 6-digit pincode.',
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Could not search location. Please check your connection.';
      });
    }
  }

  Future<void> _loadBanksForCenter() async {
    try {
      final state = globalRequestFlow.state;
      final results = _isCentroid
          ? <BloodBankModel>[]
          : await SupabaseService().getNearestBanks(
              lat: _centerLat,
              lng: _centerLng,
              bloodGroup: state.bloodGroup?.label,
              component: state.component.code,
            );
      if (mounted) {
        setState(() {
          _banks = results;
          _isLoading = false;
          _loadError = null;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          try {
            _mapController.move(
              LatLng(_centerLat, _centerLng),
              _isCentroid ? 4.8 : 12.6,
            );
          } catch (_) {}
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError =
              'Unable to load nearby blood banks right now. Please retry.';
        });
      }
    }
  }

  Future<void> _openLocationPicker() async {
    await context.push('/location?pick=1');
    if (!mounted) return;
    final flow = globalRequestFlow.state;
    _centerLat = flow.lat;
    _centerLng = flow.lng;
    _activePlaceLabel = flow.placeLabel;
    _selectedBankIndex = null;
    setState(() => _isLoading = true);
    await _loadBanksForCenter();
  }

  Future<void> _callBank(String phone) async {
    final clean = phone.replaceAll(' ', '');
    final uri = Uri.parse('tel:$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final userPoint = LatLng(_centerLat, _centerLng);

    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: ScreenHeader(title: loc.t('banks.title'), showBackButton: true),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: AppTextField(
                controller: _searchController,
                hintText:
                    'Search Hospital, City, or 6-digit Pincode (e.g. KIMS Vizag)',
                prefixIcon: Iconsax.search_normal_1,
                suffix: IconButton(
                  icon: const Icon(
                    Iconsax.location,
                    color: BrandColors.primaryAction,
                  ),
                  onPressed: _resolveGpsThenLoad,
                ),
                onSubmitted: _searchPlace,
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: BrandColors.primaryAction,
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      children: [
                        const SpeechBubble(
                          icon: Iconsax.building_4,
                          text:
                              'Check nearest blood banks first. If stock is available, call before you travel.',
                        ),
                        const SizedBox(height: 16),
                        BanksMapWidget(
                          mapController: _mapController,
                          userPoint: userPoint,
                          banks: _banks,
                          selectedBankIndex: _selectedBankIndex,
                          initialZoom: _isCentroid ? 4.8 : 12.6,
                          showUserPin: !_isCentroid,
                          onBankSelected: (index) {
                            setState(() => _selectedBankIndex = index);
                          },
                        ),
                        const SizedBox(height: 20),
                        Text(
                          loc.t('banks.title'),
                          style: BrandTypography.title2(
                            color: BrandColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isCentroid
                              ? 'Search a hospital, city, or pincode above (or tap GPS) to locate nearby blood banks'
                              : _banks.isEmpty
                              ? 'No blood banks listed near $_activePlaceLabel'
                              : _banks.every((b) => !b.isPartnerVerified)
                              ? 'Nearest public blood banks near $_activePlaceLabel (${_banks.length}) via OpenStreetMap'
                              : 'Nearest blood banks near $_activePlaceLabel (${_banks.length})',
                          style: BrandTypography.subhead(
                            color: BrandColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (_isCentroid)
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: BrandColors.background,
                              borderRadius: BorderRadius.circular(
                                BrandColors.radiusCard,
                              ),
                              border: Border.all(
                                color: BrandColors.borderSubtle,
                              ),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Iconsax.location,
                                  size: 36,
                                  color: BrandColors.primaryAction,
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Choose your hospital or city first',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: BrandTypography.fontFamily,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                    color: BrandColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Type any hospital, area, or 6-digit pincode above, or enable GPS so we can find the nearest blood banks in your city.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: BrandTypography.fontFamily,
                                    fontSize: 13,
                                    color: BrandColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                AppPillButton(
                                  label: 'Pick Hospital / Location',
                                  icon: Iconsax.location,
                                  variant: AppPillButtonVariant.secondary,
                                  onPressed: _openLocationPicker,
                                ),
                              ],
                            ),
                          )
                        else if (_loadError != null)
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: BrandColors.background,
                              borderRadius: BorderRadius.circular(
                                BrandColors.radiusCard,
                              ),
                              border: Border.all(
                                color: BrandColors.borderSubtle,
                              ),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Iconsax.wifi_square,
                                  size: 32,
                                  color: BrandColors.statusError,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _loadError!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: BrandTypography.fontFamily,
                                    fontSize: 13,
                                    color: BrandColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                AppPillButton(
                                  label: 'Retry',
                                  icon: Iconsax.refresh,
                                  variant: AppPillButtonVariant.secondary,
                                  onPressed: () {
                                    setState(() => _isLoading = true);
                                    _loadBanksForCenter();
                                  },
                                ),
                              ],
                            ),
                          )
                        else if (_banks.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: BrandColors.background,
                              borderRadius: BorderRadius.circular(
                                BrandColors.radiusCard,
                              ),
                              border: Border.all(
                                color: BrandColors.borderSubtle,
                              ),
                            ),
                            child: Column(
                              children: const [
                                Icon(
                                  Iconsax.add_circle,
                                  size: 36,
                                  color: BrandColors.textSecondary,
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'No blood banks found immediately near this pin',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: BrandTypography.fontFamily,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                    color: BrandColors.textPrimary,
                                  ),
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Tap "Search Verified Donors" below to send instant WhatsApp alerts & phone calls to registered donors nearby.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: BrandTypography.fontFamily,
                                    fontSize: 13,
                                    color: BrandColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          ..._banks.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final bank = entry.value;
                            return BankInventoryCard(
                              bank: bank,
                              isHighlighted: _selectedBankIndex == idx,
                              onCall: () => _callBank(bank.phone),
                            );
                          }),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Iconsax.info_circle,
                              size: 16,
                              color: BrandColors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                loc.t('banks.call_before'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: BrandTypography.fontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: BrandColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                color: BrandColors.background,
                border: Border(
                  top: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
                ),
              ),
              child: SafeArea(
                top: false,
                child: AppPillButton(
                  label: 'Search Verified Donors',
                  icon: Iconsax.flash_15,
                  variant: AppPillButtonVariant.primary,
                  isFullWidth: true,
                  onPressed: () {
                    if (_selectedBankIndex != null &&
                        _selectedBankIndex! < _banks.length) {
                      final bank = _banks[_selectedBankIndex!];
                      if (globalRequestFlow.state.hospitalName.isEmpty) {
                        globalRequestFlow.setHospitalDetails(
                          name: bank.name,
                          area: bank.city,
                        );
                      }
                    }
                    context.push('/details');
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
