// ============================================================================
// BloodNorms | public_banks_screen.dart
// Pan-India Public Blood Banks Directory (/b) with Live Search & OSM Discovery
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
import '../../../shared/widgets/app_nav_bar.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/speech_bubble.dart';
import '../widgets/bank_inventory_card.dart';
import '../widgets/public_banks_map_widget.dart';

class PublicBanksScreen extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final String? initialPlace;
  final String? initialBloodGroup;

  const PublicBanksScreen({
    super.key,
    this.initialLat,
    this.initialLng,
    this.initialPlace,
    this.initialBloodGroup,
  });

  @override
  State<PublicBanksScreen> createState() => _PublicBanksScreenState();
}

class _PublicBanksScreenState extends State<PublicBanksScreen> {
  List<BloodBankModel> _banks = [];
  bool _isLoading = true;
  String? _loadError;
  late final MapController _mapController;
  final TextEditingController _searchController = TextEditingController();
  int? _selectedBankIndex;
  double _centerLat = AppConstants.defaultLat;
  double _centerLng = AppConstants.defaultLng;
  String _activeCityLabel = 'India';

  bool get _isCentroid =>
      (_centerLat - AppConstants.defaultLat).abs() < 0.001 &&
      (_centerLng - AppConstants.defaultLng).abs() < 0.001;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    if (widget.initialLat != null && widget.initialLng != null) {
      _centerLat = widget.initialLat!;
      _centerLng = widget.initialLng!;
      _activeCityLabel = (widget.initialPlace?.trim().isNotEmpty == true)
          ? widget.initialPlace!.trim()
          : 'Selected Area';
      _fetchBanks();
    } else {
      _initLocationAndFetch();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _initLocationAndFetch() async {
    try {
      final pos = await LocationService.getCurrentPosition();
      if (pos != null && mounted) {
        _centerLat = pos.latitude;
        _centerLng = pos.longitude;
        final label = await LocationService.reverseGeocode(
          pos.latitude,
          pos.longitude,
        );
        if (mounted && label != null) {
          _activeCityLabel = label;
        }
      }
    } catch (_) {}
    await _fetchBanks();
  }

  Future<void> _fetchBanks() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final results = _isCentroid
          ? <BloodBankModel>[]
          : await SupabaseService().getNearestBanks(
              lat: _centerLat,
              lng: _centerLng,
              bloodGroup: widget.initialBloodGroup,
            );
      if (mounted) {
        setState(() {
          _banks = results;
          _isLoading = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          try {
            _mapController.move(
              LatLng(_centerLat, _centerLng),
              _isCentroid ? 4.8 : 12.5,
            );
          } catch (_) {}
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError = 'Unable to load blood banks directory right now.';
        });
      }
    }
  }

  Future<void> _searchCityOrPincode(String query) async {
    final q = query.trim();
    if (q.length < 2) return;
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final hits = await LocationService.searchPlace(q);
      if (!mounted) return;
      if (hits.isNotEmpty) {
        _centerLat = hits.first.lat;
        _centerLng = hits.first.lng;
        _activeCityLabel = hits.first.city ?? hits.first.displayName;
        await _fetchBanks();
      } else {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not locate "$q" in India. Try city name or pincode.',
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Location search failed. Please check your connection.';
      });
    }
  }

  Future<void> _callBank(String phone) async {
    if (phone.isEmpty) return;
    final uri = Uri.parse('tel:${phone.replaceAll(' ', '')}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _launchWhatsApp() async {
    final uri = Uri.parse(
      'https://wa.me/${AppConstants.whatsappBotPhone}?text=Hi',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final cityPoint = LatLng(_centerLat, _centerLng);

    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: ScreenHeader(title: loc.t('banks.title'), showBackButton: true),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: AppTextField(
                controller: _searchController,
                hintText: 'Search city, hospital, or 6-digit pincode...',
                prefixIcon: Iconsax.search_normal_1,
                suffix: IconButton(
                  icon: const Icon(
                    Iconsax.location,
                    color: BrandColors.primaryAction,
                  ),
                  onPressed: _initLocationAndFetch,
                ),
                onSubmitted: _searchCityOrPincode,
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
                              'Live pan-India blood bank directory. Call before you travel to confirm real-time stock.',
                        ),
                        const SizedBox(height: 16),
                        PublicBanksMapWidget(
                          mapController: _mapController,
                          cityPoint: cityPoint,
                          banks: _banks,
                          selectedBankIndex: _selectedBankIndex,
                          initialZoom: _isCentroid ? 4.8 : 12.5,
                          showCenterPin: !_isCentroid,
                          onBankSelected: (idx) =>
                              setState(() => _selectedBankIndex = idx),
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
                          _banks.isEmpty
                              ? 'No listed blood banks near $_activeCityLabel'
                              : 'Blood banks near $_activeCityLabel (${_banks.length})',
                          style: BrandTypography.subhead(
                            color: BrandColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (_loadError != null)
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
                                  onPressed: _fetchBanks,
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
                            child: const Text(
                              'No blood banks listed near this area yet. Tap "Need Blood" below to mobilize nearby volunteer donors via WhatsApp & Call.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: BrandTypography.fontFamily,
                                fontSize: 13,
                                color: BrandColors.textSecondary,
                              ),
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
                      ],
                    ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: const BoxDecoration(
                color: BrandColors.background,
                border: Border(
                  top: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: AppPillButton(
                      label: 'Need Blood',
                      icon: Icons.bloodtype_rounded,
                      variant: AppPillButtonVariant.primary,
                      isFullWidth: true,
                      onPressed: () => context.push('/group'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: AppPillButton(
                      label: 'WhatsApp',
                      icon: Icons.chat_bubble_rounded,
                      variant: AppPillButtonVariant.secondary,
                      isFullWidth: true,
                      onPressed: _launchWhatsApp,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const MainAppNavBar(currentIndex: 1),
    );
  }
}
