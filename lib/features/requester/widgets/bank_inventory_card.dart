// ============================================================================
// BloodNorms | bank_inventory_card.dart
// Card component displaying blood bank stock, distance, trust score, and call CTA
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/models/blood_bank_model.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/progress_meter.dart';

class BankInventoryCard extends StatelessWidget {
  final BloodBankModel bank;
  final bool isHighlighted;
  final VoidCallback onCall;

  const BankInventoryCard({
    super.key,
    required this.bank,
    this.isHighlighted = false,
    required this.onCall,
  });

  Widget _buildPill(String text, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(BrandColors.radiusPill),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: BrandTypography.fontFamily,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final distanceKm = bank.distanceMeters / 1000.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(
          color: isHighlighted
              ? BrandColors.primaryAction
              : BrandColors.borderSubtle,
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (bank.isPartnerVerified)
                ProgressMeter.stockFreshness(
                  units: bank.unitsAvailable,
                  freshness: bank.stockFreshness,
                  size: 58,
                )
              else
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: BrandColors.iosBlueTint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: BrandColors.borderSubtle),
                  ),
                  child: const Icon(
                    Iconsax.hospital5,
                    color: BrandColors.iosBlue,
                    size: 26,
                  ),
                ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bank.name,
                      style: BrandTypography.title3(
                        color: BrandColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      bank.address,
                      style: BrandTypography.caption(
                        color: BrandColors.textSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _buildPill(
                          '${distanceKm.toStringAsFixed(1)} km',
                          BrandColors.textPrimary,
                          BrandColors.surfaceSoft,
                        ),
                        if (bank.isPartnerVerified)
                          _buildPill(
                            'Trust: ${bank.trustScore}',
                            BrandColors.statusError,
                            BrandColors.statusErrorTint,
                          )
                        else
                          _buildPill(
                            'OSM Directory · Call for Stock',
                            BrandColors.textSecondary,
                            BrandColors.surfaceSoft,
                          ),
                        if (bank.isOpen24x7)
                          _buildPill(
                            '24x7 OPEN',
                            BrandColors.statusSuccess,
                            BrandColors.statusSuccessTint,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (bank.phone.isNotEmpty) ...[
            const SizedBox(height: 12),
            AppPillButton(
              label: 'Call Blood Bank (${bank.phone})',
              icon: Iconsax.call5,
              height: 42,
              variant: AppPillButtonVariant.secondary,
              isFullWidth: true,
              onPressed: onCall,
            ),
          ],
        ],
      ),
    );
  }
}
