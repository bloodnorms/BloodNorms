// ============================================================================
// BloodNorms | whatsapp_telecom_view.dart
// Modern Minimal Telecom & Messaging Rate Cards View (INR Cost Ledger)
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../services/admin_cost_ledger_service.dart';

class WhatsAppTelecomView extends StatefulWidget {
  const WhatsAppTelecomView({super.key});

  @override
  State<WhatsAppTelecomView> createState() => _WhatsAppTelecomViewState();
}

class _WhatsAppTelecomViewState extends State<WhatsAppTelecomView> {
  late Future<List<Map<String, dynamic>>> _ratesFuture;

  @override
  void initState() {
    super.initState();
    _ratesFuture = AdminCostLedgerService().getCostRateCards();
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Itemized telecom rate cards',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: BrandColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Live network rates from the database cost_rate_cards table in INR',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontSize: 13,
              color: BrandColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _ratesFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: CupertinoActivityIndicator(),
                  ),
                );
              }
              if (snapshot.hasError) {
                return const AppEmptyState(
                  icon: CupertinoIcons.exclamationmark_triangle_fill,
                  title: 'Unable to load rate cards',
                  description:
                      'Check your Supabase connection and admin permissions.',
                );
              }
              final rows = snapshot.data ?? const [];
              if (rows.isEmpty) {
                return const AppEmptyState(
                  icon: CupertinoIcons.money_dollar_circle,
                  title: 'No rate cards configured',
                  description:
                      'Insert entries into cost_rate_cards to track live INR telecom spend.',
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    _buildRateRow(rows[i]),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildRateRow(Map<String, dynamic> row) {
    final service = (row['service_name'] ?? 'service').toString();
    final isVoice = service.toLowerCase().contains('voice') ||
        service.toLowerCase().contains('twilio');
    final unitRate =
        (row['unit_cost_inr'] as num?)?.toDouble() ??
            (row['rate_inr'] as num?)?.toDouble() ??
            0.0;
    final unitLabel = (row['unit_label'] ?? (isVoice ? 'min' : 'msg')).toString();
    final description = (row['description'] ?? 'Configured network rate card').toString();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: BrandColors.surfaceSoft,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: BrandColors.accentTint,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isVoice
                  ? CupertinoIcons.phone_fill
                  : CupertinoIcons.chat_bubble_2_fill,
              size: 16,
              color: BrandColors.accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service,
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
                  description,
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: BrandColors.background,
              borderRadius: BorderRadius.circular(BrandColors.radiusPill),
              border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
            ),
            child: Text(
              '₹${unitRate.toStringAsFixed(2)} / $unitLabel',
              style: const TextStyle(
                fontFamily: BrandTypography.fontFamily,
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: BrandColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
