// ============================================================================
// BloodNorms | hero_card.dart
// Clean, minimal hero card with quick Find Blood action pill
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../shared/i18n/app_localizations.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../donor/services/donor_auth_service.dart';
import 'active_request_conflict_dialog.dart';

/// Rapido-style top live GPS map header with floating menu/language pills,
/// "Your Location" pin, and detected address pill.
class HomeMapHeader extends StatelessWidget {
  final MapController mapController;
  final LatLng centerPoint;
  final bool hasLocation;
  final bool isDetecting;
  final VoidCallback onRefreshLocation;
  final VoidCallback onOpenMenu;
  final VoidCallback onOpenLanguageModal;

  const HomeMapHeader({
    super.key,
    required this.mapController,
    required this.centerPoint,
    required this.hasLocation,
    required this.isDetecting,
    required this.onRefreshLocation,
    required this.onOpenMenu,
    required this.onOpenLanguageModal,
  });

  @override
  Widget build(BuildContext context) {
    final langCode =
        AppLocalizations.of(context).locale.languageCode.toUpperCase();

    return SizedBox(
      height: 260,
      width: double.infinity,
      child: Stack(
        children: [
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: centerPoint,
              initialZoom: hasLocation ? 14.5 : 4.5,
            ),
            children: [
              TileLayer(
                urlTemplate: LocationService.osmTileUrl,
                userAgentPackageName: 'org.bloodnorms.emergency',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: centerPoint,
                    width: 150,
                    height: 64,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: BrandColors.statusSuccess,
                            borderRadius:
                                BorderRadius.circular(BrandColors.radiusPill),
                          ),
                          child: Text(
                            isDetecting ? 'Detecting...' : 'Your Location',
                            style: const TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: BrandColors.iosBlue,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          // Top floating Rapido-style controls (Menu left, Language + GPS right)
          Positioned(
            top: 0,
            left: 14,
            right: 14,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    InkWell(
                      borderRadius:
                          BorderRadius.circular(BrandColors.radiusPill),
                      onTap: onOpenMenu,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: BrandColors.background,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: BrandColors.borderSubtle,
                            width: 1.0,
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            CupertinoIcons.line_horizontal_3,
                            size: 19,
                            color: BrandColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      borderRadius:
                          BorderRadius.circular(BrandColors.radiusPill),
                      onTap: onOpenLanguageModal,
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: BrandColors.background,
                          borderRadius:
                              BorderRadius.circular(BrandColors.radiusPill),
                          border: Border.all(
                            color: BrandColors.borderSubtle,
                            width: 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              CupertinoIcons.globe,
                              size: 15,
                              color: BrandColors.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              langCode,
                              style: const TextStyle(
                                fontFamily: BrandTypography.fontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: BrandColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      borderRadius:
                          BorderRadius.circular(BrandColors.radiusPill),
                      onTap: isDetecting ? null : onRefreshLocation,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: BrandColors.background,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: BrandColors.borderSubtle,
                            width: 1.0,
                          ),
                        ),
                        child: Center(
                          child: isDetecting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: BrandColors.primaryAction,
                                  ),
                                )
                              : const Icon(
                                  CupertinoIcons.location_fill,
                                  size: 18,
                                  color: BrandColors.primaryAction,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Bottom edge clean gradient-free spacer; location confirmation sits clearly above Find Blood button
        ],
      ),
    );
  }
}

/// Location confirmation banner + Single clean Find Blood button + 4 Rapido-style Explore cards.
class HeroCard extends StatelessWidget {
  final Map<String, dynamic>? activeRequest;
  final String addressLabel;
  final bool hasLocation;
  final bool isDetectingLocation;
  final VoidCallback onChangeLocation;

  const HeroCard({
    super.key,
    required this.activeRequest,
    required this.addressLabel,
    required this.hasLocation,
    required this.isDetectingLocation,
    required this.onChangeLocation,
  });

  void _onFindBlood(BuildContext context) {
    if (activeRequest != null && activeRequest!['status'] == 'searching') {
      showActiveRequestConflictDialog(context, activeRequest!);
      return;
    }
    context.push('/group');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 0. Clear Location Confirmation Prompt before Find Blood
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: hasLocation
                ? BrandColors.statusSuccessTint.withValues(alpha: 0.55)
                : BrandColors.surfaceSoft,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hasLocation
                  ? BrandColors.statusSuccess.withValues(alpha: 0.25)
                  : BrandColors.borderSubtle,
              width: 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: BrandColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: BrandColors.borderSubtle),
                ),
                child: Center(
                  child: isDetectingLocation
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: BrandColors.statusSuccess,
                          ),
                        )
                      : Icon(
                          CupertinoIcons.location_solid,
                          size: 17,
                          color: hasLocation
                              ? BrandColors.statusSuccess
                              : BrandColors.primaryAction,
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isDetectingLocation
                          ? 'Detecting your location...'
                          : (hasLocation
                              ? 'We detected your location. Find blood here?'
                              : 'Location not detected yet'),
                      style: BrandTypography.caption(
                        color: BrandColors.textSecondary,
                      ).copyWith(fontWeight: FontWeight.w600, fontSize: 11.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      addressLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BrandTypography.body(
                        color: BrandColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                onTap: onChangeLocation,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: BrandColors.background,
                    borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                    border: Border.all(
                      color: BrandColors.borderStrong,
                      width: 1.0,
                    ),
                  ),
                  child: const Text(
                    'Change',
                    style: TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: BrandColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 1. Single Clean "Find Blood" Primary Button -> opens Blood Group Selection
        AppPillButton(
          label: 'Find Blood',
          icon: CupertinoIcons.drop_fill,
          variant: AppPillButtonVariant.primary,
          isFullWidth: true,
          height: 52,
          onPressed: () => _onFindBlood(context),
        ),
        const SizedBox(height: 20),

        // 2. 4 Clean Rapido-style Service Cards
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Explore',
              style: BrandTypography.title(color: BrandColors.textPrimary)
                  .copyWith(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
            GestureDetector(
              onTap: () => context.push('/b'),
              child: Row(
                children: [
                  Text(
                    'View All',
                    style: BrandTypography.caption(
                      color: BrandColors.textSecondary,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    CupertinoIcons.chevron_right,
                    size: 13,
                    color: BrandColors.textSecondary,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _QuickServiceTile(
              icon: CupertinoIcons.drop_fill,
              label: 'Find Blood',
              iconColor: BrandColors.primaryAction,
              bgColor: BrandColors.primaryTint,
              onTap: () => _onFindBlood(context),
            ),
            const SizedBox(width: 10),
            _QuickServiceTile(
              icon: CupertinoIcons.building_2_fill,
              label: 'Blood Banks',
              iconColor: BrandColors.iosBlue,
              bgColor: BrandColors.iosBlueTint,
              onTap: () => context.push('/b'),
            ),
            const SizedBox(width: 10),
            _QuickServiceTile(
              icon: CupertinoIcons.calendar_today,
              label: 'Camps',
              iconColor: BrandColors.statusWarning,
              bgColor: BrandColors.statusWarningTint,
              onTap: () => context.push('/donor/camps'),
            ),
            const SizedBox(width: 10),
            _QuickServiceTile(
              icon: CupertinoIcons.heart_fill,
              label: 'Donor',
              iconColor: BrandColors.statusSuccess,
              bgColor: BrandColors.statusSuccessTint,
              onTap: () async {
                final isAuthed = await DonorAuthService.isAuthenticated();
                if (!context.mounted) return;
                context.push(isAuthed ? '/donor' : '/donor/login');
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickServiceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color iconColor;
  final Color bgColor;
  final VoidCallback onTap;

  const _QuickServiceTile({
    required this.icon,
    required this.label,
    required this.iconColor,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              height: 68,
              decoration: BoxDecoration(
                color: BrandColors.surfaceSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
              ),
              child: Center(
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, size: 22, color: iconColor),
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BrandTypography.caption(color: BrandColors.textPrimary)
                  .copyWith(fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
