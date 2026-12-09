// ============================================================================
// BloodNorms | donor_radar_card.dart
// Clean, minimal radar card component with expanding pulse rings and metric badges
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';
import 'donor_stat_badge.dart';
import 'radar_painter.dart';
import 'rapido_motion.dart';

export 'donor_stat_badge.dart';
export 'radar_painter.dart';

class DonorRadarCard extends StatefulWidget {
  final double currentRingKm;
  final int contactedCount;
  final int acceptedCount;
  final int needUnits;

  const DonorRadarCard({
    super.key,
    required this.currentRingKm,
    required this.contactedCount,
    required this.acceptedCount,
    required this.needUnits,
  });

  @override
  State<DonorRadarCard> createState() => _DonorRadarCardState();
}

class _DonorRadarCardState extends State<DonorRadarCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _radarController;

  @override
  void initState() {
    super.initState();
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _radarController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Column(
        children: [
          // Radar Graphic Area with Pulse Animation
          SizedBox(
            height: 180,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _radarController,
                  builder: (context, child) {
                    return CustomPaint(
                      size: const Size(180, 180),
                      painter: DuoRadarPainter(
                        animationValue: _radarController.value,
                        ringKm: widget.currentRingKm,
                      ),
                    );
                  },
                ),
                // Center Radar Ping Pulse
                const RapidoPulseBeacon(
                  color: BrandColors.primaryAction,
                  size: 34,
                ),
                Positioned(
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: BrandColors.background,
                      borderRadius: BorderRadius.circular(
                        BrandColors.radiusPill,
                      ),
                      border: Border.all(
                        color: BrandColors.borderSubtle,
                        width: 1.0,
                      ),
                      boxShadow: BrandColors.shadowSubtle,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: BrandColors.primaryAction,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'SEARCHING ${widget.currentRingKm.toStringAsFixed(1)} KM',
                          style: const TextStyle(
                            fontFamily: BrandTypography.fontFamily,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: BrandColors.brandInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 3 Metrics Badges
          Row(
            children: [
              Expanded(
                child: DuoStatBadge(
                  icon: Iconsax.profile_2user5,
                  label: 'CONTACTED',
                  value: '${widget.contactedCount}',
                  color: BrandColors.brandInk,
                  bg: BrandColors.surfaceSoft,
                  border: BrandColors.borderSubtle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DuoStatBadge(
                  icon: Iconsax.tick_circle5,
                  label: 'AGREED',
                  value: '${widget.acceptedCount}',
                  color: BrandColors.statusSuccess,
                  bg: BrandColors.statusSuccessTint,
                  border: BrandColors.borderSubtle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DuoStatBadge(
                  icon: Iconsax.drop3,
                  label: 'NEEDED',
                  value: '${widget.needUnits}',
                  color: BrandColors.statusError,
                  bg: BrandColors.statusErrorTint,
                  border: BrandColors.borderSubtle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

typedef RadarCard = DuoRadarCard;

/// Backward compatibility alias for existing code.
typedef DuoRadarCard = DonorRadarCard;
