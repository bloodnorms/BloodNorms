// ============================================================================
// BloodNorms | dpdp_registry_view.dart
// Modern Minimal DPDP Act Right-to-be-Forgotten & Erasure Requests Desk
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_empty_state.dart';

class DPDPRegistryView extends StatelessWidget {
  final List<Map<String, dynamic>> dpdpRequests;

  const DPDPRegistryView({super.key, required this.dpdpRequests});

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'DPDP erasure requests',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: BrandColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Digital Personal Data Protection Act compliance and right-to-be-forgotten audit registry',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontSize: 13,
              color: BrandColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          if (dpdpRequests.isEmpty)
            const AppEmptyState(
              icon: Iconsax.shield_tick5,
              title: 'No pending DPDP requests',
              description:
                  'Right-to-be-forgotten and data correction requests will appear here.',
            )
          else
            ...dpdpRequests.map((d) {
              final rawId = (d['id'] ?? '').toString();
              final shortId = rawId.length > 6
                  ? rawId.substring(0, 6)
                  : (rawId.isEmpty ? 'pending' : rawId);
              final statusRaw = (d['status'] ?? 'processed').toString();
              final statusLower = statusRaw.toLowerCase();
              final isProcessed =
                  statusLower == 'processed' || statusLower == 'completed';

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: BrandColors.surfaceSoft,
                  borderRadius: BorderRadius.circular(BrandColors.radiusCard),
                  border: Border.all(
                    color: BrandColors.borderSubtle,
                    width: 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: BrandColors.statusErrorTint,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Iconsax.user_minus,
                        size: 16,
                        color: BrandColors.statusError,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Right-to-be-forgotten (#$shortId)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: BrandColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Phone: ${d['phone_masked'] ?? 'masked'} · Channel: ${d['request_type'] ?? 'app'}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontSize: 12,
                              color: BrandColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isProcessed
                            ? BrandColors.statusSuccessTint
                            : BrandColors.statusWarningTint,
                        borderRadius: BorderRadius.circular(
                          BrandColors.radiusPill,
                        ),
                      ),
                      child: Text(
                        statusRaw.isEmpty
                            ? 'Processed'
                            : '${statusRaw[0].toUpperCase()}${statusRaw.substring(1)}',
                        style: TextStyle(
                          fontFamily: BrandTypography.fontFamily,
                          color: isProcessed
                              ? BrandColors.statusSuccess
                              : BrandColors.statusWarning,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
