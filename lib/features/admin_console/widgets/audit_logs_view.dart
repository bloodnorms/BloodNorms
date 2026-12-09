// ============================================================================
// BloodNorms | audit_logs_view.dart
// Modern Minimal Cryptographically Logged Audit Feed View
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_empty_state.dart';

class AuditLogsView extends StatelessWidget {
  final List<Map<String, dynamic>> auditLogs;

  const AuditLogsView({super.key, required this.auditLogs});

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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Audit log ledger',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: BrandColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Append-only cryptographic security audit trail',
                      style: TextStyle(
                        fontFamily: BrandTypography.fontFamily,
                        fontSize: 13,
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
                  color: BrandColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                ),
                child: Text(
                  '${auditLogs.length} events',
                  style: const TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: BrandColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (auditLogs.isEmpty)
            const AppEmptyState(
              icon: Iconsax.search_status,
              title: 'No audit events loaded',
              description:
                  'Admin actions, security audits, and staff sign-ins will record here.',
            )
          else
            ...auditLogs.map(
              (log) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: BrandColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(
                          BrandColors.radiusPill,
                        ),
                      ),
                      child: Text(
                        log['time']?.toString() ?? 'Recent',
                        style: const TextStyle(
                          fontFamily: BrandTypography.fontFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: BrandColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            log['action']?.toString() ?? 'action',
                            style: const TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: BrandColors.textPrimary,
                            ),
                          ),
                          Text(
                            log['detail']?.toString() ?? '',
                            style: const TextStyle(
                              fontFamily: BrandTypography.fontFamily,
                              fontSize: 12,
                              color: BrandColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
