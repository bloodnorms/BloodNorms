// ============================================================================
// BloodNorms | hero_card.dart
// Clean, minimal hero card with quick Find Blood action pill
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart' hide Path;
import '../../../shared/services/location_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';
import 'active_request_conflict_dialog.dart';

/// Clean Rapido-style expandable live GPS map viewport with callout location pin
/// anchored directly on [centerPoint] and an inline edit pen button.
class HomeMapHeader extends StatelessWidget {
  final MapController mapController;
  final LatLng centerPoint;
  final bool hasLocation;
  final bool isDetecting;
  final String addressLabel;
  final VoidCallback onEditLocation;

  const HomeMapHeader({
    super.key,
    required this.mapController,
    required this.centerPoint,
    required this.hasLocation,
    required this.isDetecting,
    required this.addressLabel,
    required this.onEditLocation,
  });

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final markerW = (screenW - 28).clamp(240.0, 380.0);

    return SizedBox.expand(
      child: FlutterMap(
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
                width: markerW,
                height: 128,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MapLocationCalloutBubble(
                      hasLocation: hasLocation,
                      isDetecting: isDetecting,
                      addressLabel: addressLabel,
                      onEditLocation: onEditLocation,
                    ),
                    const SizedBox(height: 3),
                    // Concentric green GPS dot aligned directly at Marker vertical center (64px)
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: hasLocation
                            ? const Color(0xFF15803D)
                            : BrandColors.primaryAction,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: BrandColors.shadowFloating,
                      ),
                      child: Center(
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 55),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MapLocationCalloutBubble extends StatelessWidget {
  final bool hasLocation;
  final bool isDetecting;
  final String addressLabel;
  final VoidCallback onEditLocation;

  const _MapLocationCalloutBubble({
    required this.hasLocation,
    required this.isDetecting,
    required this.addressLabel,
    required this.onEditLocation,
  });

  @override
  Widget build(BuildContext context) {
    final cleanLabel = isDetecting
        ? 'Detecting your location...'
        : addressLabel.trim();
    final commaIdx = cleanLabel.indexOf(',');
    final primaryText = commaIdx > 0
        ? cleanLabel.substring(0, commaIdx + 1)
        : cleanLabel;
    final secondaryText = commaIdx > 0 ? cleanLabel.substring(commaIdx + 1) : '';

    return Center(
      child: RapidoTapBounce(
        scaleDown: 0.98,
        borderRadius: BorderRadius.circular(BrandColors.radiusPill),
        onTap: onEditLocation,
        child: CustomPaint(
          painter: _RapidoCalloutBubblePainter(),
          child: Container(
            height: 52,
            padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: hasLocation
                        ? const Color(0xFF15803D)
                        : BrandColors.primaryAction,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Flexible(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: primaryText,
                          style: const TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: BrandColors.brandInk,
                          ),
                        ),
                        if (secondaryText.isNotEmpty)
                          TextSpan(
                            text: secondaryText,
                            style: const TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: BrandColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: BrandColors.surfaceSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.edit_rounded,
                      size: 15,
                      color: BrandColors.brandInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RapidoCalloutBubblePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const tailH = 8.0;
    const tailHalfW = 8.5;
    final pillH = size.height - tailH;
    final r = pillH / 2;
    final cx = size.width / 2;
    final w = size.width;

    final path = Path()
      ..moveTo(cx - tailHalfW, pillH)
      ..lineTo(r, pillH)
      ..arcTo(
        Rect.fromLTWH(0, 0, pillH, pillH),
        1.5707963267948966,
        3.141592653589793,
        false,
      )
      ..lineTo(w - r, 0)
      ..arcTo(
        Rect.fromLTWH(w - pillH, 0, pillH, pillH),
        -1.5707963267948966,
        3.141592653589793,
        false,
      )
      ..lineTo(cx + tailHalfW, pillH)
      ..quadraticBezierTo(cx + 2.5, pillH + 1.5, cx, size.height)
      ..quadraticBezierTo(cx - 2.5, pillH + 1.5, cx - tailHalfW, pillH)
      ..close();

    canvas.drawShadow(path, const Color(0x28000000), 6.0, false);
    canvas.drawPath(path, Paint()..color = BrandColors.background);
    canvas.drawPath(
      path,
      Paint()
        ..color = BrandColors.borderSubtle
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Clean separated location prompt + Rapido search & voice bar + primary Find Blood CTA
/// + Featured 2x2 Rapido-style cards.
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
        // 1. Centered Clean Status Prompt (Location pill stays floating cleanly on map above)
        Center(
          child: Text(
            isDetectingLocation
                ? 'Detecting your current location...'
                : (hasLocation
                      ? 'Location detected • Find blood here?'
                      : 'Pin your location above to start search'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: BrandTypography.caption(
              color: BrandColors.textSecondary,
            ).copyWith(fontWeight: FontWeight.w600, fontSize: 12.5),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Single Clean Fully-Rounded Find Blood CTA Pill
        AppPillButton(
          label: 'Find Blood',
          icon: Iconsax.drop3,
          variant: AppPillButtonVariant.primary,
          isFullWidth: true,
          height: 54,
          borderRadius: BrandColors.radiusPill,
          onPressed: () => _onFindBlood(context),
        ),
      ],
    );
  }
}
