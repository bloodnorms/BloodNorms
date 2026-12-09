// ============================================================================
// BloodNorms | closed_request_banner.dart
// Status banner showing a recently closed or fulfilled request
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';

class ClosedRequestBanner extends StatelessWidget {
  final Map<String, dynamic> activeRequest;
  final VoidCallback onDismiss;

  const ClosedRequestBanner({
    super.key,
    required this.activeRequest,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final isCancelled = activeRequest['status'] == 'cancelled';
    final hospital = activeRequest['hospital_name']?.toString() ?? 'Hospital';
    final outcome =
        activeRequest['outcome']?.toString() ??
        (isCancelled ? 'Cancelled' : 'Completed');
    final accentColor = isCancelled
        ? BrandColors.statusError
        : BrandColors.statusSuccess;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isCancelled
            ? BrandColors.statusErrorTint
            : BrandColors.statusSuccessTint,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isCancelled
                ? Iconsax.close_circle5
                : Iconsax.tick_circle,
            color: accentColor,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCancelled
                      ? 'Previous Request Cancelled'
                      : 'Previous Request Fulfilled',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
                Text(
                  '$hospital ($outcome)',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 11.5,
                    color: BrandColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onDismiss,
            child: const Text(
              'DISMISS',
              style: TextStyle(
                fontFamily: BrandTypography.fontFamily,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: BrandColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
